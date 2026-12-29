import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models.dart';
import '../data/repositories.dart';
import '../services/ai_tutor_service.dart';
import '../services/spotify_service.dart';

class AppController extends ChangeNotifier {
  final EduraRepository repository;
  final AiTutorService aiService;
  final SpotifyService spotifyService;

  static const _kSessionUserId = 'edura_session_user_id';
  static const _kThemeMode = 'edura_theme_mode';
  static const _kAiProvider = 'edura_ai_provider';
  static const _kAiEndpoint = 'edura_ai_endpoint';
  static const _kAiApiKey = 'edura_ai_api_key';
  static const _kAiModel = 'edura_ai_model';
  static const _kSpotifyClientId = 'edura_spotify_client_id';
  static const _kSpotifyAccessToken = 'edura_spotify_access_token';
  static const _kSpotifyRefreshToken = 'edura_spotify_refresh_token';
  static const _kSpotifyDisplayName = 'edura_spotify_display_name';
  static const _kSpotifyVerifier = 'edura_spotify_pkce_verifier';

  bool _initialized = false;
  ThemeMode _themeMode = ThemeMode.system;
  UserWithProfile? _currentAccount;
  AiTutorConfig _aiConfig = const AiTutorConfig();
  SpotifyConfig _spotifyConfig = const SpotifyConfig();
  int _dataRevision = 0;

  AppController({
    EduraRepository? repository,
    AiTutorService? aiService,
    SpotifyService? spotifyService,
  })  : repository = repository ?? EduraRepository(),
        aiService = aiService ?? AiTutorService(),
        spotifyService = spotifyService ?? SpotifyService();

  bool get initialized => _initialized;
  ThemeMode get themeMode => _themeMode;
  UserWithProfile? get currentAccount => _currentAccount;
  AppUser? get currentUser => _currentAccount?.user;
  UserProfile? get currentProfile => _currentAccount?.profile;
  bool get isLoggedIn => _currentAccount != null;
  bool get isAdmin => _currentAccount?.user.isAdmin ?? false;
  AiTutorConfig get aiConfig => _aiConfig;
  SpotifyConfig get spotifyConfig => _spotifyConfig;
  int get dataRevision => _dataRevision;

  void bumpDataRevision() {
    _dataRevision++;
    notifyListeners();
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeStr = prefs.getString(_kThemeMode) ?? 'system';
      _themeMode = switch (themeStr) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

      _aiConfig = AiTutorConfig(
        provider: prefs.getString(_kAiProvider) ?? 'openai_compatible',
        endpoint: prefs.getString(_kAiEndpoint) ?? '',
        apiKey: prefs.getString(_kAiApiKey) ?? '',
        model: prefs.getString(_kAiModel) ?? '',
      );

      _spotifyConfig = SpotifyConfig(
        clientId: prefs.getString(_kSpotifyClientId) ?? '',
        accessToken: prefs.getString(_kSpotifyAccessToken) ?? '',
        refreshToken: prefs.getString(_kSpotifyRefreshToken) ?? '',
        connectedDisplayName: prefs.getString(_kSpotifyDisplayName) ?? '',
      );

      final userId = prefs.getString(_kSessionUserId);
      if (userId != null && userId.isNotEmpty) {
        _currentAccount = await repository.getUserWithProfile(userId);
        if (_currentAccount == null) {
          await prefs.remove(_kSessionUserId);
        }
      }
    } catch (_) {
      // Keep safe defaults if prefs or DB initialization encounters an issue
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_kThemeMode, value);
  }

  Future<String> register({
    required String fullName,
    required String email,
    required String password,
    required String educationLevel,
    String interests = '',
  }) async {
    final res = await repository.register(
      fullName: fullName,
      email: email,
      password: password,
      educationLevel: educationLevel,
      interests: interests,
    );
    _currentAccount = res.account;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSessionUserId, res.account.user.id);
    _dataRevision++;
    notifyListeners();
    return res.recoveryCode;
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final account = await repository.login(email: email, password: password);
    _currentAccount = account;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSessionUserId, account.user.id);
    _dataRevision++;
    notifyListeners();
  }

  Future<void> logout() async {
    _currentAccount = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSessionUserId);
    notifyListeners();
  }

  Future<void> refreshAccount() async {
    final userId = _currentAccount?.user.id;
    if (userId == null) return;
    _currentAccount = await repository.getUserWithProfile(userId);
    _dataRevision++;
    notifyListeners();
  }

  Future<void> updateProfile(UserProfile profile) async {
    await repository.updateProfile(profile);
    await refreshAccount();
  }

  Future<void> grantHiddenAdminAccess(String userId) async {
    await repository.grantHiddenAdminRole(userId);
    await refreshAccount();
  }

  Future<void> saveAiConfig(AiTutorConfig config) async {
    _aiConfig = config;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAiProvider, config.provider);
    await prefs.setString(_kAiEndpoint, config.endpoint);
    await prefs.setString(_kAiApiKey, config.apiKey);
    await prefs.setString(_kAiModel, config.model);
    notifyListeners();
  }

  Future<void> saveSpotifyClientId(String clientId) async {
    _spotifyConfig = SpotifyConfig(
      clientId: clientId.trim(),
      accessToken: _spotifyConfig.accessToken,
      refreshToken: _spotifyConfig.refreshToken,
      connectedDisplayName: _spotifyConfig.connectedDisplayName,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSpotifyClientId, clientId.trim());
    notifyListeners();
  }

  Future<void> savePkceVerifier(String verifier) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSpotifyVerifier, verifier);
  }

  Future<String?> getPkceVerifier() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kSpotifyVerifier);
  }

  Future<void> saveSpotifySession({
    required String accessToken,
    required String refreshToken,
    required String displayName,
  }) async {
    _spotifyConfig = SpotifyConfig(
      clientId: _spotifyConfig.clientId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      connectedDisplayName: displayName,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSpotifyAccessToken, accessToken);
    await prefs.setString(_kSpotifyRefreshToken, refreshToken);
    await prefs.setString(_kSpotifyDisplayName, displayName);
    notifyListeners();
  }

  Future<void> disconnectSpotify() async {
    _spotifyConfig = SpotifyConfig(clientId: _spotifyConfig.clientId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSpotifyAccessToken);
    await prefs.remove(_kSpotifyRefreshToken);
    await prefs.remove(_kSpotifyDisplayName);
    await prefs.remove(_kSpotifyVerifier);
    notifyListeners();
  }
}

/// InheritedNotifier to cleanly share AppController without extra packages.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }
}
