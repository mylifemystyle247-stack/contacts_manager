import 'package:go_router/go_router.dart';
import '../models/contact.dart';
import 'screens.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const ContactsListScreen(),
    ),
    GoRoute(
      path: '/editor',
      builder: (context, state) {
        final existing = state.extra is Contact ? state.extra as Contact : null;
        return ContactEditorScreen(existing: existing);
      },
    ),
    GoRoute(
      path: '/contact/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return ContactDetailScreen(contactId: id);
      },
    ),
  ],
);
