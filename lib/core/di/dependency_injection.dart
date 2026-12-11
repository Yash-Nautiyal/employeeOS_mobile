import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:employeeos/core/di/service_locator.dart';
import 'package:employeeos/view/chat/data/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

Future<void> initDependencies() async {
  // ---------------------------------------------------------------------------
  // 1. Core / External
  // ---------------------------------------------------------------------------
  // Register the Supabase client as a singleton so the same connection is reused.
  ServiceLocator.registerSingleton<SupabaseClient>(Supabase.instance.client);

  // ---------------------------------------------------------------------------
  // 2. Chat Feature Integration
  // ---------------------------------------------------------------------------

  // Data Sources
  ServiceLocator.registerSingleton<ChatRemoteDataSource>(
    ChatRemoteDataSourceImpl(supabase: sl<SupabaseClient>()),
  );

  // Repositories
  ServiceLocator.registerSingleton<ChatRepository>(
    ChatRepositoryImpl(remoteDataSource: sl<ChatRemoteDataSource>()),
  );

  // Use Cases (Registered as singletons because they hold no state)
  ServiceLocator.registerSingleton<ListenToConversationsUseCase>(
    ListenToConversationsUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<ListenToMessagesUseCase>(
    ListenToMessagesUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<GetOlderMessagesUseCase>(
    GetOlderMessagesUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<RefreshMessagesUseCase>(
    RefreshMessagesUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<SendMessageUseCase>(
    SendMessageUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<AddReactionUseCase>(
    AddReactionUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<CreateConversationUseCase>(
    CreateConversationUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<GetAvailableUsersUseCase>(
    GetAvailableUsersUseCase(sl<ChatRepository>()),
  );
  ServiceLocator.registerSingleton<MarkConversationAsReadUseCase>(
    MarkConversationAsReadUseCase(sl<ChatRepository>()),
  );

  // Chat blocs are created by the screens that own them (ChatScreen,
  // ChatConversationScreen), so their streams close with those screens.
}
