import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/contact.dart';
import '../state/contacts_providers.dart';

class ContactsListScreen extends ConsumerStatefulWidget {
  const ContactsListScreen({super.key});

  @override
  ConsumerState<ContactsListScreen> createState() => _ContactsListScreenState();
}

class _ContactsListScreenState extends ConsumerState<ContactsListScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(contactsListProvider.notifier).loadMore();
    }
  }

  Future<void> _refreshPageOne() async {
    final notifier = ref.read(contactsListProvider.notifier);
    await notifier.syncNow(pullRemote: true);
    await notifier.loadInitial(query: _searchController.text);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(contactsListProvider);
    final isOnline = ref.watch(isOnlineProvider).asData?.value ?? true;
    final pendingCount = ref.watch(pendingQueueCountProvider).asData?.value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            tooltip: 'Sync now',
            icon: const Icon(Icons.sync),
            onPressed: _refreshPageOne,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/editor'),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          if (!isOnline || pendingCount > 0)
            MaterialBanner(
              content: Text(
                !isOnline
                    ? 'Offline mode — changes are queued ($pendingCount pending)'
                    : '$pendingCount queued change(s) ready to sync',
              ),
              actions: [
                TextButton(
                  onPressed: () => ref
                      .read(contactsListProvider.notifier)
                      .syncNow(pullRemote: false),
                  child: const Text('Retry'),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search name, email, or phone',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(searchQueryProvider.notifier).setQuery('');
                          ref
                              .read(contactsListProvider.notifier)
                              .loadInitial(query: '');
                          setState(() {});
                        },
                      ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (value) {
                _searchDebounce?.cancel();
                setState(() {});
                _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                  if (!mounted) return;
                  ref.read(searchQueryProvider.notifier).setQuery(value);
                  ref.read(contactsListProvider.notifier).loadInitial(query: value);
                });
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshPageOne,
              child: listState.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : listState.error != null && listState.items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline, size: 40),
                                  const SizedBox(height: 8),
                                  Text('${listState.error}'),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    onPressed: _refreshPageOne,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : listState.items.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                  child: Text(
                                      'No contacts yet. Pull to sync or tap +.'),
                                ),
                              ],
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              itemCount: listState.items.length +
                                  (listState.isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= listState.items.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                        child: CircularProgressIndicator()),
                                  );
                                }
                                final contact = listState.items[index];
                                final email = contact.email.trim();
                                final phone = contact.phone.trim();
                                final subtitleParts = [
                                  if (email.isNotEmpty) email,
                                  if (phone.isNotEmpty) phone,
                                ];
                                final subtitleText = subtitleParts.isEmpty
                                    ? 'No email or phone'
                                    : subtitleParts.join(' • ');

                                return ListTile(
                                  leading: CircleAvatar(
                                    child: Text(
                                      contact.firstName.isNotEmpty
                                          ? contact.firstName[0].toUpperCase()
                                          : '?',
                                    ),
                                  ),
                                  title: Text(contact.fullName.isEmpty
                                      ? 'Unnamed Contact'
                                      : contact.fullName),
                                  subtitle: Text(subtitleText),
                                  trailing:
                                      _SyncBadge(status: contact.syncStatus),
                                  onTap: () =>
                                      context.push('/contact/${contact.id}'),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  final String status;
  const _SyncBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'pending' => ('Pending', Colors.orange),
      'failed' => ('Failed', Colors.red),
      _ => ('Synced', Colors.green),
    };
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      backgroundColor: color.withValues(alpha: 0.14),
      side: BorderSide(color: color.withValues(alpha: 0.4)),
      visualDensity: VisualDensity.compact,
    );
  }
}

class ContactDetailScreen extends ConsumerWidget {
  final String contactId;
  const ContactDetailScreen({super.key, required this.contactId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(contactsRepositoryProvider);
    return FutureBuilder<Contact?>(
      future: repo.getContactById(contactId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final contact = snapshot.data;
        if (contact == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Contact')),
            body: const Center(child: Text('Contact not found.')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(contact.fullName),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => context.push('/editor', extra: contact),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Delete contact?'),
                      content: Text(
                        'Delete ${contact.fullName}? This change will sync when online.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(dialogContext).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  await ref
                      .read(contactsListProvider.notifier)
                      .deleteContact(contact.id);
                  if (context.mounted) context.pop();
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: const Icon(Icons.email),
                title: const Text('Email'),
                subtitle: Text(
                    contact.email.trim().isEmpty ? '—' : contact.email.trim()),
              ),
              ListTile(
                leading: const Icon(Icons.phone),
                title: const Text('Phone'),
                subtitle: Text(
                    contact.phone.trim().isEmpty ? '—' : contact.phone.trim()),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_sync),
                title: const Text('Sync Status'),
                subtitle: Text(contact.syncStatus),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ContactEditorScreen extends ConsumerStatefulWidget {
  final Contact? existing;
  const ContactEditorScreen({super.key, this.existing});

  @override
  ConsumerState<ContactEditorScreen> createState() => _ContactEditorScreenState();
}

class _ContactEditorScreenState extends ConsumerState<ContactEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstController;
  late final TextEditingController _lastController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _firstController =
        TextEditingController(text: widget.existing?.firstName ?? '');
    _lastController = TextEditingController(text: widget.existing?.lastName ?? '');
    _emailController = TextEditingController(text: widget.existing?.email ?? '');
    _phoneController = TextEditingController(text: widget.existing?.phone ?? '');
  }

  @override
  void dispose() {
    _firstController.dispose();
    _lastController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final notifier = ref.read(contactsListProvider.notifier);

    if (widget.existing == null) {
      await notifier.createContact(
        firstName: _firstController.text,
        lastName: _lastController.text,
        email: _emailController.text,
        phone: _phoneController.text,
      );
    } else {
      await notifier.updateContact(
        widget.existing!.copyWith(
          firstName: _firstController.text.trim(),
          lastName: _lastController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
        ),
      );
    }

    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Contact' : 'New Contact')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _firstController,
              decoration: const InputDecoration(labelText: 'First name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _lastController,
              decoration: const InputDecoration(labelText: 'Last name'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return null;
                final valid = RegExp(r'^[^@\\s]+@[^@\\s]+\\.[^@\\s]+\$').hasMatch(value);
                return valid ? null : 'Enter a valid email address';
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Phone'),
              keyboardType: TextInputType.phone,
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return null;
                final digitsOnly = value.replaceAll(RegExp(r'[\\s\\-\\+\\(\\)]'), '');
                final valid = RegExp(r'^\\d{7,15}\$').hasMatch(digitsOnly);
                return valid ? null : 'Enter a valid phone number';
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save Contact'),
            ),
          ],
        ),
      ),
    );
  }
}

