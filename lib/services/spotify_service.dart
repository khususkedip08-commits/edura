import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants.dart';
import '../core/security.dart';

class SpotifyConfig {
  final String clientId;
  final String accessToken;
  final String refreshToken;
  final String connectedDisplayName;

  const SpotifyConfig({
    this.clientId = '',
    this.accessToken = '',
    this.refreshToken = '',
    this.connectedDisplayName = '',
  });

  bool get hasClientId => clientId.trim().isNotEmpty;
  bool get isConnected => accessToken.trim().isNotEmpty;
}

class SpotifyRemotePlaylist {
  final String id;
  final String name;
  final String externalUrl;
  final int trackCount;

  const SpotifyRemotePlaylist({
    required this.id,
    required this.name,
    required this.externalUrl,
    required this.trackCount,
  });
}

class SpotifyException implements Exception {
  final String message;
  const SpotifyException(this.message);
  @override
  String toString() => message;
}

/// Official Spotify OAuth 2.0 PKCE helper and Web API reader.
/// Does NOT extract audio illegally and never simulates a fake connection.
class SpotifyService {
  final http.Client _client;

  SpotifyService({http.Client? client}) : _client = client ?? http.Client();

  String? extractPlaylistId(String url) {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme == 'spotify' && uri.pathSegments.length >= 2) {
      return uri.pathSegments[1];
    }
    final idx = uri.pathSegments.indexOf('playlist');
    if (idx != -1 && idx + 1 < uri.pathSegments.length) {
      return uri.pathSegments[idx + 1];
    }
    return null;
  }

  String? buildEmbedUrl(String spotifyUrl) {
    final id = extractPlaylistId(spotifyUrl);
    if (id == null || id.isEmpty) return null;
    return 'https://open.spotify.com/embed/playlist/$id';
  }

  Uri buildAuthorizeUri({
    required String clientId,
    required String codeVerifier,
    required String state,
  }) {
    final challenge = EduraSecurity.codeChallengeS256(codeVerifier);
    return Uri.https('accounts.spotify.com', '/authorize', {
      'response_type': 'code',
      'client_id': clientId.trim(),
      'scope': 'playlist-read-private playlist-read-collaborative user-read-private',
      'redirect_uri': EduraConstants.spotifyRedirectUri,
      'code_challenge_method': 'S256',
      'code_challenge': challenge,
      'state': state,
    });
  }

  Future<({String accessToken, String refreshToken, String displayName})> exchangeCode({
    required String clientId,
    required String code,
    required String codeVerifier,
  }) async {
    final response = await _client.post(
      Uri.parse('https://accounts.spotify.com/api/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'authorization_code',
        'code': code.trim(),
        'redirect_uri': EduraConstants.spotifyRedirectUri,
        'client_id': clientId.trim(),
        'code_verifier': codeVerifier,
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SpotifyException(
        'Gagal menukar kode OAuth Spotify (HTTP ${response.statusCode}).',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final accessToken = (data['access_token'] as String?) ?? '';
    final refreshToken = (data['refresh_token'] as String?) ?? '';
    if (accessToken.isEmpty) {
      throw const SpotifyException('Token akses Spotify tidak diterima.');
    }

    String displayName = 'Akun Spotify';
    final meResp = await _client.get(
      Uri.parse('https://api.spotify.com/v1/me'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (meResp.statusCode == 200) {
      final me = jsonDecode(meResp.body) as Map<String, dynamic>;
      displayName = (me['display_name'] as String?) ??
          (me['id'] as String?) ??
          'Akun Spotify';
    }

    return (
      accessToken: accessToken,
      refreshToken: refreshToken,
      displayName: displayName,
    );
  }

  Future<List<SpotifyRemotePlaylist>> fetchUserPlaylists(String accessToken) async {
    final response = await _client.get(
      Uri.parse('https://api.spotify.com/v1/me/playlists?limit=20'),
      headers: {'Authorization': 'Bearer ${accessToken.trim()}'},
    );

    if (response.statusCode == 401) {
      throw const SpotifyException('Sesi Spotify telah berakhir. Silakan hubungkan ulang.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SpotifyException('Gagal memuat playlist Spotify (HTTP ${response.statusCode}).');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>?) ?? [];
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      final externalUrls = map['external_urls'] as Map<String, dynamic>?;
      final tracks = map['tracks'] as Map<String, dynamic>?;
      return SpotifyRemotePlaylist(
        id: (map['id'] as String?) ?? '',
        name: (map['name'] as String?) ?? 'Playlist',
        externalUrl: (externalUrls?['spotify'] as String?) ?? '',
        trackCount: (tracks?['total'] as int?) ?? 0,
      );
    }).toList();
  }
}
