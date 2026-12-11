-- Chat thread pagination: load a thread's newest messages first, older ones
-- page by page (keyset on created_at, id), and single messages for realtime.
-- Run in the Supabase SQL editor or via `supabase db push`.
--
-- Additive only: new indexes and new functions. get_conversation_by_id and
-- get_user_conversations are left as they are, so older app builds still work.
--
-- Like the existing chat RPCs these are SECURITY DEFINER and do not check that
-- the caller is a participant.

-- Keyset scans over one thread, newest first.
CREATE INDEX IF NOT EXISTS messages_conversation_created_id_idx
  ON public.messages (conversation_id, created_at DESC, id DESC);

-- Every message JSON looks up its attachments by message_id.
CREATE INDEX IF NOT EXISTS attachments_message_id_idx
  ON public.attachments (message_id);

-- One message as the app reads it. Same shape as the messages inside
-- get_conversation_by_id, plus each reaction's id (realtime deletes carry only
-- that id).
CREATE OR REPLACE FUNCTION public.chat_message_json(m public.messages)
RETURNS json
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT json_build_object(
    'id', m.id,
    'sender_id', m.sender_id,
    'body', m.body,
    'content_type', m.content_type,
    'parent_id', m.parent_id,
    'created_at', m.created_at,
    'is_edited', m.is_edited,
    'attachments', (
      SELECT COALESCE(json_agg(json_build_object(
        'id', a.id, 'name', a.name, 'path', a.path, 'preview', a.preview,
        'size', a.size, 'type', a.type, 'created_at', a.created_at
      ) ORDER BY a.created_at, a.id), '[]'::json)
      FROM attachments a WHERE a.message_id = m.id
    ),
    'reactions', (
      SELECT COALESCE(json_agg(json_build_object(
        'id', r.id, 'user_id', r.user_id, 'emoji', r.emoji
      )), '[]'::json)
      FROM message_reactions r WHERE r.message_id = m.id
    )
  )
$$;

-- Internal helper; only the functions below call it.
REVOKE EXECUTE ON FUNCTION public.chat_message_json(public.messages)
  FROM PUBLIC, anon, authenticated;

-- Up to p_limit (1..100) messages older than the cursor, or the newest ones
-- when the cursor is null. Returns {"messages": [...oldest first], "has_more": bool}.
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

-- The given messages, only if they belong to the conversation; oldest first.
-- Realtime uses it to refresh one changed message.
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
$$;

-- get_conversation_by_id with only the newest page of messages, plus has_more.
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
  SELECT json_build_object(
    'id', c.id,
    'name', c.name,
    'is_group', c.is_group,
    'created_at', c.created_at,
    'groups', (
      SELECT json_build_object('group_name', g.group_name, 'group_icon', g.group_icon)
      FROM groups g WHERE g.conversation_id = c.id LIMIT 1
    ),
    'participants', (
      SELECT COALESCE(json_agg(json_build_object(
        'id', u.id,
        'email', u.email,
        'full_name', u.full_name,
        'phone_number', u.phone_number,
        'avatar_url', u.avatar_url,
        'role', u.role,
        'status', u.status
      )), '[]'::json)
      FROM conversation_participants cp
      JOIN user_info u ON cp.participant_id = u.id
      WHERE cp.conversation_id = c.id
    ),
    'messages', pg.page -> 'messages',
    'has_more', pg.page -> 'has_more'
  )
  FROM conversations c
  CROSS JOIN LATERAL (
    SELECT get_messages_page(c.id, p_limit)::jsonb AS page
  ) pg
  WHERE c.id = p_conversation_id
$$;

-- Let PostgREST see the new functions now.
NOTIFY pgrst, 'reload schema';
