import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Displays every field of a single [Experience].
///
/// Menghapus entri (DELETE terautentikasi) mengembalikan `true` ke layar daftar
/// agar daftar dimuat ulang.
class ExperienceDetailScreen extends StatefulWidget {
  const ExperienceDetailScreen({super.key, required this.experience});

  final Experience experience;

  @override
  State<ExperienceDetailScreen> createState() => _ExperienceDetailScreenState();
}

class _ExperienceDetailScreenState extends State<ExperienceDetailScreen> {
  bool _isDeleting = false;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    final local = date.toLocal();
    return '${local.day} ${_months[local.month - 1]} ${local.year}';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete() async {
    final id = widget.experience.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete experience?'),
        content: Text('"${widget.experience.title}" will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;
    final token = context.read<AuthState>().token;
    if (token == null) return;

    setState(() => _isDeleting = true);
    try {
      await context.read<ApiClient>().deleteExperience(id, token: token);
      if (!mounted) return;
      Navigator.pop(context, true);
      return;
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AuthState>().logout();
        if (!mounted) return;
      }
      _showMessage(e.friendlyMessage);
    } on http.ClientException {
      if (!mounted) return;
      _showMessage('Unable to connect to server. Please try again.');
    }
    if (mounted) setState(() => _isDeleting = false);
  }

  @override
  Widget build(BuildContext context) {
    final experience = widget.experience;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final imageUrl = experience.thumbnail.trim();

    Widget section(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            value,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(experience.title),
        actions: [
          if (experience.id != null)
            IconButton(
              onPressed: _isDeleting ? null : _delete,
              tooltip: 'Delete experience',
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (imageUrl.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        imageUrl,
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.broken_image_outlined),
                              SizedBox(width: 8),
                              Text('Image could not be loaded'),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  Text(
                    experience.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        label: Text(experience.categoryLabel),
                        backgroundColor: colors.primaryContainer,
                        labelStyle: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Chip(
                        label: Text(
                          experience.isOngoing ? 'Ongoing' : 'Completed',
                        ),
                      ),
                    ],
                  ),
                  section('Description', experience.description),
                  section('Started', _formatDate(experience.startedAt)),
                  section(
                    'Ended',
                    experience.isOngoing
                        ? 'Still ongoing'
                        : _formatDate(experience.endedAt),
                  ),
                  section('Stars', '${experience.starCount}'),
                  if (experience.starredByNames.trim().isNotEmpty)
                    section('Starred by', experience.starredByNames),
                  section(
                    'Thumbnail URL',
                    imageUrl.isEmpty ? 'Not provided' : imageUrl,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
