-- Chat: row level security, participant checks, a light inbox and one-call
-- conversation creation. Run in the Supabase SQL editor or via
-- `supabase db push`, after 20261211120000_chat_message_pagination.sql.
--
-- conversation_participants.participant_id references user_info.id, which
-- references auth.users.id, so auth.uid() identifies a participant.
--
-- Older app builds stop working once this runs: get_user_conversations,
-- get_conversation_by_id and the 3-argument toggle_chat_reaction are revoked
-- from app roles (not dropped; GRANT EXECUTE restores them).

-- ---------------------------------------------------------------------------
-- Membership

-- Whether the signed-in user is in the conversation.
CREATE OR REPLACE FUNCTION public.is_chat_participant(p_conversation_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM conversation_participants cp
    WHERE cp.conversation_id = p_conversation_id
      AND cp.participant_id = auth.uid()
  )
$$;

REVOKE EXECUTE ON FUNCTION public.is_chat_participant(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_chat_participant(uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- Thread RPCs from the pagination migration, now for participants only.
-- Non-participants get an empty page / no messages / null.

CREATE OR REPLACE FUNCTION public.get_messages_page(
  p_conversation_id uuid,
  p_limit int DEFAULT 30,
  p_before_created_at timestamptz DEFAULT NULL,
  p_before_id uuid DEFAULT NULL
)
RETURNS json
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH lim AS (
    SELECT greatest(1, least(coalesce(p_limit, 30), 100)) AS n
  ),
  page AS (
    -- One row past the page tells whether there is more.
    SELECT m.id,
           row_number() OVER (ORDER BY m.created_at DESC, m.id DESC) AS rn
    FROM messages m
    WHERE m.conversation_id = p_conversation_id
      AND is_chat_participant(p_conversation_id)
      AND (p_before_created_at IS NULL
           OR (m.created_at, m.id) < (p_before_created_at, p_before_id))
    ORDER BY m.created_at DESC, m.id DESC
    LIMIT (SELECT n FROM lim) + 1
  )
  SELECT json_build_object(
    'messages', COALESCE((
      SELECT json_agg(chat_message_json(m) ORDER BY m.created_at, m.id)
      FROM page p JOIN messages m ON m.id = p.id
      WHERE p.rn <= (SELECT n FROM lim)
    ), '[]'::json),
    'has_more', EXISTS (SELECT 1 FROM page WHERE rn > (SELECT n FROM lim))
  )
$$;

CREATE OR REPLACE FUNCTION public.get_messages_by_ids(
  p_conversation_id uuid,
  p_message_ids uuid[]
)
RETURNS json
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(json_agg(chat_message_json(m) ORDER BY m.created_at, m.id),
                  '[]'::json)
  FROM messages m
  WHERE m.conversation_id = p_conversation_id
    AND m.id = ANY (p_message_ids)
    AND is_chat_participant(p_conversation_id)
$$;

-- One conversation's header (id, name, group, participants) as the app reads
-- it. Shared by the thread page and the inbox.
CREATE OR REPLACE FUNCTION public.chat_conversation_json(c public.conversations)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT jsonb_build_object(
    'id', c.id,
    'name', c.name,
    'is_group', c.is_group,
    'created_at', c.created_at,
    'groups', (
      SELECT jsonb_build_object('group_name', g.group_name, 'group_icon', g.group_icon)
      FROM groups g WHERE g.conversation_id = c.id LIMIT 1
    ),
    'participants', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'id', u.id,
        'email', u.email,
        'full_name', u.full_name,
        'phone_number', u.phone_number,
        'avatar_url', u.avatar_url,
        'role', u.role,
        'status', u.status
      )), '[]'::jsonb)
      FROM conversation_participants cp
      JOIN user_info u ON cp.participant_id = u.id
      WHERE cp.conversation_id = c.id
    )
  )
$$;

REVOKE EXECUTE ON FUNCTION public.chat_conversation_json(public.conversations)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_conversation_page(
  p_conversation_id uuid,
  p_limit int DEFAULT 30
)
RETURNS json
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (chat_conversation_json(c) || jsonb_build_object(
    'messages', pg.page -> 'messages',
    'has_more', pg.page -> 'has_more'
  ))::json
  FROM conversations c
  CROSS JOIN LATERAL (
    SELECT get_messages_page(c.id, p_limit)::jsonb AS page
  ) pg
  WHERE c.id = p_conversation_id
    AND is_chat_participant(p_conversation_id)
$$;

-- ---------------------------------------------------------------------------
-- Inbox: the signed-in user's conversations, each with only its newest
-- message and an unread count, newest activity first. Replaces
-- get_user_conversations(p_user_id), which returned every message.
--
-- Unread: messages from others after this user's last_read_at, as in
-- get_user_conversations (none while it is null).

CREATE OR REPLACE FUNCTION public.get_inbox()
RETURNS json
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(json_agg(row ORDER BY last_at DESC NULLS LAST), '[]'::json)
  FROM (
    SELECT
      (chat_conversation_json(c) || jsonb_build_object(
        'messages', CASE WHEN last_m.msg IS NULL THEN '[]'::jsonb
                         ELSE jsonb_build_array(chat_message_json(last_m.msg)::jsonb) END,
        'unreadCount', (
          SELECT count(*) FROM messages m
          WHERE m.conversation_id = c.id
            AND m.sender_id <> auth.uid()
            AND m.created_at > me.last_read_at
        )
      ))::json AS row,
      coalesce((last_m.msg).created_at, c.created_at) AS last_at
    FROM conversation_participants me
    JOIN conversations c ON c.id = me.conversation_id
    LEFT JOIN LATERAL (
      SELECT m AS msg FROM messages m
      WHERE m.conversation_id = c.id
      ORDER BY m.created_at DESC, m.id DESC
      LIMIT 1
    ) last_m ON true
    WHERE me.participant_id = auth.uid()
  ) inbox
$$;

REVOKE EXECUTE ON FUNCTION public.get_inbox() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_inbox() TO authenticated;

-- ---------------------------------------------------------------------------
-- Reactions as the signed-in user, same rules as the 3-argument version:
-- one reaction per user per message; the same emoji again removes it, another
-- emoji replaces it.

CREATE OR REPLACE FUNCTION public.toggle_chat_reaction(
  p_message_id uuid,
  p_emoji text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_conversation uuid;
  v_existing_id uuid;
  v_existing_emoji text;
BEGIN
  SELECT conversation_id INTO v_conversation
  FROM messages WHERE id = p_message_id;
  IF v_conversation IS NULL OR NOT is_chat_participant(v_conversation) THEN
    RAISE EXCEPTION 'Not a participant' USING ERRCODE = '42501';
  END IF;

  SELECT id, emoji INTO v_existing_id, v_existing_emoji
  FROM message_reactions
  WHERE message_id = p_message_id AND user_id = auth.uid()
  LIMIT 1;

  IF v_existing_id IS NULL THEN
    INSERT INTO message_reactions (message_id, user_id, emoji)
    VALUES (p_message_id, auth.uid(), p_emoji);
  ELSIF v_existing_emoji = p_emoji THEN
    DELETE FROM message_reactions WHERE id = v_existing_id;
  ELSE
    UPDATE message_reactions SET emoji = p_emoji WHERE id = v_existing_id;
  END IF;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.toggle_chat_reaction(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_chat_reaction(uuid, text) TO authenticated;

-- ---------------------------------------------------------------------------
-- Creating a conversation in one transaction: the conversation, its group
-- row, and its participants (always including the caller). A one-to-one chat
-- that already exists is returned instead of a duplicate. The app sends the
-- first message afterwards (attachments are uploaded to storage first).

CREATE OR REPLACE FUNCTION public.create_conversation(
  p_participant_ids uuid[],
  p_is_group boolean DEFAULT false,
  p_group_name text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_me uuid := auth.uid();
  v_people uuid[];
  v_id uuid;
BEGIN
  IF v_me IS NULL THEN
    RAISE EXCEPTION 'Not signed in' USING ERRCODE = '42501';
  END IF;
  SELECT array_agg(DISTINCT p) INTO v_people
  FROM unnest(array_append(coalesce(p_participant_ids, '{}'), v_me)) p;
  IF cardinality(v_people) < 2 THEN
    RAISE EXCEPTION 'A conversation needs someone else';
  END IF;

  IF NOT p_is_group AND cardinality(v_people) = 2 THEN
    SELECT c.id INTO v_id
    FROM conversations c
    JOIN conversation_participants cp ON cp.conversation_id = c.id
    WHERE NOT c.is_group
    GROUP BY c.id
    HAVING array_agg(cp.participant_id ORDER BY cp.participant_id)
         = (SELECT array_agg(p ORDER BY p) FROM unnest(v_people) p)
    LIMIT 1;
    IF v_id IS NOT NULL THEN
      RETURN v_id;
    END IF;
  END IF;

  INSERT INTO conversations (is_group, name)
  VALUES (p_is_group, p_group_name)
  RETURNING id INTO v_id;

  IF p_is_group THEN
    INSERT INTO groups (conversation_id, group_name)
    VALUES (v_id, p_group_name);
  END IF;

  INSERT INTO conversation_participants (conversation_id, participant_id)
  SELECT v_id, p FROM unnest(v_people) p;

  RETURN v_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.create_conversation(uuid[], boolean, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_conversation(uuid[], boolean, text)
  TO authenticated;

-- ---------------------------------------------------------------------------
-- Row level security. The chat tables had none and granted ALL to anon, so
-- anyone with the app's anon key could read or change every chat through the
-- REST API. Reads are limited to participants; writes the app makes directly
-- (send, attachments, last_read_at) to the signed-in user's own rows; the
-- rest goes through the SECURITY DEFINER functions above. Realtime follows
-- the SELECT policies.
-- messages.created_at already defaults to now(); the app stops sending it.

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.message_reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY chat_conversations_select ON public.conversations
  FOR SELECT TO authenticated USING (is_chat_participant(id));

CREATE POLICY chat_participants_select ON public.conversation_participants
  FOR SELECT TO authenticated USING (is_chat_participant(conversation_id));
CREATE POLICY chat_participants_update_own ON public.conversation_participants
  FOR UPDATE TO authenticated
  USING (participant_id = auth.uid()) WITH CHECK (participant_id = auth.uid());

CREATE POLICY chat_groups_select ON public.groups
  FOR SELECT TO authenticated USING (is_chat_participant(conversation_id));

CREATE POLICY chat_messages_select ON public.messages
  FOR SELECT TO authenticated USING (is_chat_participant(conversation_id));
CREATE POLICY chat_messages_insert_own ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (sender_id = auth.uid() AND is_chat_participant(conversation_id));

CREATE POLICY chat_attachments_select ON public.attachments
  FOR SELECT TO authenticated USING (EXISTS (
    SELECT 1 FROM messages m
    WHERE m.id = message_id AND is_chat_participant(m.conversation_id)));
CREATE POLICY chat_attachments_insert_own ON public.attachments
  FOR INSERT TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM messages m
    WHERE m.id = message_id AND m.sender_id = auth.uid()));

CREATE POLICY chat_reactions_select ON public.message_reactions
  FOR SELECT TO authenticated USING (EXISTS (
    SELECT 1 FROM messages m
    WHERE m.id = message_id AND is_chat_participant(m.conversation_id)));

CREATE POLICY chat_notifications_select_own ON public.chat_notifications
  FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY chat_notifications_update_own ON public.chat_notifications
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Old entry points: take them away from app roles (not dropped).
-- get_user_conversations returned any user's inbox for a p_user_id;
-- get_conversation_by_id any conversation; toggle_chat_reaction(p_user_id)
-- let a caller react as anyone.

-- By name, whatever their argument types; the new 2-argument
-- toggle_chat_reaction is kept.
DO $$
DECLARE
  f regprocedure;
BEGIN
  FOR f IN
    SELECT p.oid::regprocedure FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND (p.proname IN ('get_user_conversations', 'get_conversation_by_id')
           OR (p.proname = 'toggle_chat_reaction' AND p.pronargs <> 2))
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f);
  END LOOP;
END;
$$;

NOTIFY pgrst, 'reload schema';
