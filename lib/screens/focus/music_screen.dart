import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services/spotify_service.dart';
import '../../state/app_controller.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  List<SavedSpotifyPlaylist> _saved = [];
  List<SpotifyRemotePlaylist> _remote = [];
  bool _loadingRemote = false;
  String? _remoteError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSaved());
  }

  Future<void> _loadSaved() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final list = await app.repository.getSpotifyPlaylists(user.id);
    if (!mounted) return;
    setState(() => _saved = list);

    if (app.spotifyConfig.isConnected) {
      await _fetchRemotePlaylists();
    }
  }

  Future<void> _fetchRemotePlaylists() async {
    final app = AppScope.of(context);
    setState(() {
      _loadingRemote = true;
      _remoteError = null;
    });
    try {
      final list = await app.spotifyService.fetchUserPlaylists(
        app.spotifyConfig.accessToken,
      );
      if (!mounted) return;
      setState(() => _remote = list);
    } on SpotifyException catch (e) {
      if (!mounted) return;
      setState(() => _remoteError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _remoteError = 'Gagal terhubung ke Spotify API: $e');
    } finally {
      if (mounted) setState(() => _loadingRemote = false);
    }
  }

  Future<void> _openSpotifyConfigDialog() async {
    final app = AppScope.of(context);
    final ctrl = TextEditingController(text: app.spotifyConfig.clientId);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfigurasi Spotify OAuth'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Buat aplikasi di Spotify Developer Dashboard.\n'
              '2. Tambahkan Redirect URI:\n   ${EduraConstants.spotifyRedirectUri}\n'
              '3. Masukkan Client ID di bawah ini.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Spotify Client ID',
                hintText: 'Masukkan Client ID resmi',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true) {
      await app.saveSpotifyClientId(ctrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Spotify Client ID disimpan.')),
        );
      }
    }
    ctrl.dispose();
  }

  Future<void> _startOAuthPkce() async {
    final app = AppScope.of(context);
    if (!app.spotifyConfig.hasClientId) {
      await _openSpotifyConfigDialog();
      return;
    }
    final verifier = EduraSecurity.generateCodeVerifier();
    final state = EduraSecurity.generateId('st');
    await app.savePkceVerifier(verifier);
    final authUri = app.spotifyService.buildAuthorizeUri(
      clientId: app.spotifyConfig.clientId,
      codeVerifier: verifier,
      state: state,
    );
    await launchUrl(authUri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    _showCodeExchangeDialog();
  }

  Future<void> _showCodeExchangeDialog() async {
    final codeCtrl = TextEditingController();
    final app = AppScope.of(context);
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Masukkan Kode OAuth'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Setelah menyetujui akses di Spotify, tempel nilai parameter "code" dari URL callback ${EduraConstants.spotifyRedirectUri}?code=...',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'Authorization Code'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Tutup')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Hubungkan')),
        ],
      ),
    );
    if (submitted == true && codeCtrl.text.trim().isNotEmpty) {
      try {
        final verifier = await app.getPkceVerifier();
        if (verifier == null || verifier.isEmpty) {
          throw const SpotifyException('Verifier PKCE tidak ditemukan. Ulangi otorisasi.');
        }
        final res = await app.spotifyService.exchangeCode(
          clientId: app.spotifyConfig.clientId,
          code: codeCtrl.text.trim(),
          codeVerifier: verifier,
        );
        await app.saveSpotifySession(
          accessToken: res.accessToken,
          refreshToken: res.refreshToken,
          displayName: res.displayName,
        );
        await _fetchRemotePlaylists();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Terhubung ke Spotify sebagai ${res.displayName}.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghubungkan Spotify: $e')),
          );
        }
      }
    }
    codeCtrl.dispose();
  }

  Future<void> _addPlaylistDialog() async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    String category = 'Fokus';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Simpan Playlist Spotify'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Nama Playlist'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL Playlist Spotify',
                  hintText: 'https://open.spotify.com/playlist/...',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: const [
                  DropdownMenuItem(value: 'Fokus', child: Text('Fokus')),
                  DropdownMenuItem(value: 'Favorit', child: Text('Favorit')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => category = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (saved == true && titleCtrl.text.trim().isNotEmpty && urlCtrl.text.trim().isNotEmpty) {
      if (!mounted) {
        titleCtrl.dispose();
        urlCtrl.dispose();
        return;
      }
      final app = AppScope.of(context);
      final user = app.currentUser;
      if (user != null) {
        await app.repository.saveSpotifyPlaylist(
          SavedSpotifyPlaylist(
            id: EduraSecurity.generateId('spl'),
            userId: user.id,
            title: titleCtrl.text.trim(),
            spotifyUrl: urlCtrl.text.trim(),
            category: category,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
        await _loadSaved();
      }
    }
    titleCtrl.dispose();
    urlCtrl.dispose();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cfg = app.spotifyConfig;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('EDURA Music'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan Spotify OAuth',
            onPressed: _openSpotifyConfigDialog,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addPlaylistDialog,
        icon: const Icon(Icons.playlist_add_rounded),
        label: const Text('Simpan Playlist'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: [
          EduraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: cfg.isConnected
                            ? EduraColors.successSoft
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.library_music_outlined,
                        color: cfg.isConnected
                            ? EduraColors.success
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Integrasi Resmi Spotify', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          EduraBadge(
                            label: cfg.isConnected ? 'Terhubung' : 'Belum terhubung',
                            backgroundColor: cfg.isConnected
                                ? EduraColors.successSoft
                                : EduraColors.warningSoft,
                            textColor: cfg.isConnected
                                ? EduraColors.success
                                : EduraColors.warning,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  cfg.isConnected
                      ? 'Terhubung sebagai ${cfg.connectedDisplayName} melalui OAuth 2.0 PKCE resmi.'
                      : 'EDURA hanya menggunakan OAuth resmi Spotify dan Spotify Embed/App resmi tanpa mengambil audio secara ilegal. Konfigurasi Client ID Anda untuk menghubungkan akun.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!cfg.isConnected)
                      FilledButton.icon(
                        onPressed: _startOAuthPkce,
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: Text(cfg.hasClientId ? 'Hubungkan Spotify' : 'Atur Client ID'),
                      )
                    else ...[
                      OutlinedButton.icon(
                        onPressed: _fetchRemotePlaylists,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Muat Ulang Playlist'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await app.disconnectSpotify();
                          setState(() => _remote = []);
                        },
                        icon: const Icon(Icons.link_off_rounded, size: 18),
                        label: const Text('Putuskan'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (cfg.isConnected) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Playlist Akun Spotify Anda'),
            const SizedBox(height: 8),
            if (_loadingRemote)
              const LoadingStateView(message: 'Mengambil playlist dari Spotify...')
            else if (_remoteError != null)
              ErrorStateView(message: _remoteError!, onRetry: _fetchRemotePlaylists)
            else if (_remote.isEmpty)
              EduraCard(
                child: Text(
                  'Tidak ada playlist ditemukan pada akun Spotify ini.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              ..._remote.map((pl) {
                final embedUrl = app.spotifyService.buildEmbedUrl(pl.externalUrl);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: EduraCard(
                    child: Row(
                      children: [
                        const Icon(Icons.queue_music_rounded, color: EduraColors.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pl.name, style: theme.textTheme.titleSmall),
                              Text('${pl.trackCount} lagu', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        if (embedUrl != null)
                          IconButton(
                            tooltip: 'Buka Embed Player',
                            onPressed: () => _openUrl(embedUrl),
                            icon: const Icon(Icons.web_rounded, size: 20),
                          ),
                        IconButton(
                          tooltip: 'Buka di Spotify',
                          onPressed: () => _openUrl(pl.externalUrl),
                          icon: const Icon(Icons.open_in_new_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
          const SizedBox(height: 20),
          const SectionHeader(title: 'Playlist Fokus & Favorit Tersimpan'),
          const SizedBox(height: 8),
          if (_saved.isEmpty)
            EduraCard(
              child: Text(
                'Belum ada tautan playlist tersimpan. Ketuk tombol "Simpan Playlist" untuk menyimpan playlist belajar favorit dari Spotify.',
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            ..._saved.map((p) {
              final embedUrl = app.spotifyService.buildEmbedUrl(p.spotifyUrl);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EduraCard(
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          p.category == 'Fokus'
                              ? Icons.center_focus_strong_outlined
                              : Icons.favorite_outline_rounded,
                          size: 20,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title, style: theme.textTheme.titleSmall),
                            Text(p.category, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      if (embedUrl != null)
                        IconButton(
                          tooltip: 'Buka Spotify Embed',
                          onPressed: () => _openUrl(embedUrl),
                          icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                        ),
                      IconButton(
                        tooltip: 'Buka Tautan',
                        onPressed: () => _openUrl(p.spotifyUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 19),
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        onPressed: () async {
                          await app.repository.deleteSpotifyPlaylist(p.id);
                          _loadSaved();
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
