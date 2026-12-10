part of '../pos_local_store.dart';

/// Sign-in, registration and password flows for [PosLocalStore].
mixin PosAuthStore on ChangeNotifier {
  PosLocalDatabase get _database;
  PosHybridDatabase? get _cloudApi;
  set _cloudApi(PosHybridDatabase? value);
  List<StaffMemberData> get _staffMembers;
  bool get _isInitialized;
  String get _activeStoreId;
  set _activeStoreId(String value);
  String? get currentUserId;
  Future<void> refreshFromServer();
  Future<void> _saveUiConfig();
  String? get _currentUserId;
  set _currentUserId(String? value);
  set _authenticatedUser(StaffMemberData? value);
  StaffRoleData? get _authenticatedRole;
  set _authenticatedRole(StaffRoleData? value);
  StaffRoleData? staffRoleById(String roleId);
  StaffRoleData _staffRoleFromMap(Map<String, Object?> map);
  String? get _lastAuthError;
  set _lastAuthError(String? value);
  bool get _isLoggedIn;
  set _isLoggedIn(bool value);
  PhpApiClient? get cloudApi;
  Map<String, Object?> _staffMemberToMap(StaffMemberData staff);
  StaffMemberData _staffMemberFromMap(Map<String, Object?> map);
  List<StaffRoleData> get _staffRoles;
  StorePreferences get _storePreferences;
  StaffMemberData? get currentUser;
  AppProfileData get profile;
  Future<StaffMemberData> addStaffMember({
    required String name,
    String email = '',
    required String phone,
    required String roleId,
    String username = '',
    String? password,
    String employeeNumber = '',
    String jobTitle = '',
    String department = '',
    String hireDate = '',
    String employmentType = '',
    double hourlyRate = 0,
    String emergencyContactName = '',
    String emergencyContactPhone = '',
    String emergencyContactRelation = '',
    String address = '',
    String notes = '',
    String? avatarPath,
    StaffStatus status = StaffStatus.active,
  });
  Future<StaffMemberData> saveStaffMember(StaffMemberData staff,
      {String? cloudPassword});
  ({String hash, String salt}) _hashPassword(String password);
  bool get _disposed;
  bool get _hasInjectedDatabase;
  Future<void> reloadFromLocal({bool preserveCart = true});
  Future<AuditLogEntry> recordAuditEvent({
    required AuditModule module,
    required String action,
    AuditSeverity severity = AuditSeverity.info,
    required String entityType,
    String entityId = '',
    String entityLabel = '',
    required String summary,
    Map<String, String> beforeValues = const <String, String>{},
    Map<String, String> afterValues = const <String, String>{},
    Map<String, String> metadata = const <String, String>{},
    String? actorIdOverride,
    String? actorNameOverride,
    String? actorRoleOverride,
  });

  bool _verifyPassword(String password, String salt, String hash) {
    return StaffCredentials.verifyPassword(password, salt: salt, hash: hash);
  }

  bool _phoneMatches(String storedPhone, String inputIdentifier) {
    final trimmedInput = inputIdentifier.trim();
    if (!RegExp(r'^[+0-9\s\-()]+$').hasMatch(trimmedInput)) {
      return false;
    }
    final a = storedPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final b = trimmedInput.replaceAll(RegExp(r'[^0-9]'), '');
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    // Compare last 9 digits so 07XXXXXXXX, 2557XXXXXXXX, and +2557XXXXXXXX match.
    if (a.length >= 9 && b.length >= 9) {
      return a.substring(a.length - 9) == b.substring(b.length - 9);
    }
    return b.length >= 6 && (a.endsWith(b) || b.endsWith(a));
  }

  String _normalizeUsername(String raw) {
    return raw
        .trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'\s+'), '');
  }

  StaffMemberData? _findStaffMatch(
    String identifier, {
    String? serverUserId,
    List<StaffMemberData>? pool,
  }) {
    final candidates = pool ?? _staffMembers;
    final normalized = _normalizeUsername(identifier).toLowerCase();
    final expectedStaffId =
        serverUserId != null && serverUserId.isNotEmpty ? 'staff-$serverUserId' : null;
    if (serverUserId != null && serverUserId.isNotEmpty) {
      for (final staff in candidates) {
        if (staff.id == expectedStaffId || staff.id == serverUserId) {
          return staff;
        }
      }
    }
    // Check exact username match first so a username containing digits
    // (e.g. "cashier1") never collides with a phone number suffix.
    if (normalized.isNotEmpty) {
      for (final staff in candidates) {
        final staffUser = _normalizeUsername(staff.username).toLowerCase();
        if (staffUser.isNotEmpty && staffUser == normalized) {
          return staff;
        }
      }
    }
    for (final staff in candidates) {
      final staffPhone = staff.phone.trim().replaceAll(RegExp(r'\s+'), '');
      if (staffPhone.isNotEmpty && _phoneMatches(staffPhone, identifier)) {
        return staff;
      }
    }
    return null;
  }

  Future<bool> login(String identifier, String password) async {
    _lastAuthError = null;
    final trimmed = _normalizeUsername(identifier);
    if (trimmed.isEmpty || password.isEmpty) {
      _lastAuthError = 'missing_credentials';
      return false;
    }

    StaffMemberData? member = _findStaffMatch(trimmed);
    String? matchedCrossStoreId;
    final activeInvalid = member != null &&
        (!member.hasLogin ||
            !member.isActive ||
            !_verifyPassword(password, member.passwordSalt, member.passwordHash));
    if (member == null || activeInvalid) {
      // Fallback across all local store branches so a staff member from
      // another store (including if an admin reused a username across stores)
      // routes straight into their assigned store instead of leaking into another.
      try {
        final allRows = await _database.loadAllStaffMembers();
        for (final row in allRows) {
          final candidate = _staffMemberFromMap(row);
          if (_findStaffMatch(trimmed, pool: [candidate]) == null) continue;
          if (!candidate.hasLogin || !candidate.isActive) {
            if (member == null) {
              member = candidate;
              matchedCrossStoreId = row['store_id'] as String?;
            }
            continue;
          }
          if (_verifyPassword(
            password,
            candidate.passwordSalt,
            candidate.passwordHash,
          )) {
            member = candidate;
            matchedCrossStoreId = row['store_id'] as String?;
            break;
          }
          if (member == null) {
            member = candidate;
            matchedCrossStoreId = row['store_id'] as String?;
          }
        }
      } catch (_) {}
    }

    if (member == null) {
      // If user is not yet in local SQLite (e.g. freshly installed app or new device),
      // attempt online authentication with the server first.
      final api = cloudApi;
      if (api != null) {
        try {
          await api.authenticate(
            phone: trimmed,
            password: password,
            register: false,
          );
          await _database.saveSyncSession(
            endpoint: api.baseUrl,
            token: api.token ?? '',
            user: api.user,
          );
          final serverStoreId = (api.user['store_id'] as String?)?.trim() ?? '';
          if (serverStoreId.isNotEmpty &&
              !api.isOwner &&
              serverStoreId != _activeStoreId) {
            _activeStoreId = serverStoreId;
            await _saveUiConfig();
          }
          if (_cloudApi != null) {
            await _cloudApi!.switchStoreScope(_activeStoreId);
            _cloudApi!.onSynced = () {
              if (!_disposed && _isInitialized) {
                reloadFromLocal();
              }
            };
            _cloudApi!.startAutoSync();
          }
          await refreshFromServer();

          final serverUserId = api.user['id'] as String?;
          final expectedStaffId =
              serverUserId != null ? 'staff-$serverUserId' : null;

          // After refreshing from server, match the staff member by server ID,
          // normalized phone number, or username.
          for (final staff in _staffMembers) {
            final staffPhone =
                staff.phone.trim().replaceAll(RegExp(r'\s+'), '');
            final staffUser =
                staff.username.trim().replaceAll(RegExp(r'\s+'), '');
            if ((expectedStaffId != null && staff.id == expectedStaffId) ||
                (serverUserId != null && staff.id == serverUserId) ||
                (staffPhone.isNotEmpty && _phoneMatches(staffPhone, trimmed)) ||
                (staffUser.isNotEmpty &&
                    staffUser.toLowerCase() == trimmed.toLowerCase())) {
              member = staff;
              break;
            }
          }

          if (member != null) {
            // Cache local password hash so offline re-login works on this device.
            final credentials = _hashPassword(password);
            final updatedMember = member.copyWith(
              passwordHash: credentials.hash,
              passwordSalt: credentials.salt,
              updatedAt: DateTime.now().toIso8601String(),
            );
            final idx =
                _staffMembers.indexWhere((s) => s.id == updatedMember.id);
            if (idx != -1) {
              _staffMembers[idx] = updatedMember;
              await _database.cacheStaffMemberLocal({
                ..._staffMemberToMap(updatedMember),
                'store_id': _activeStoreId,
              });
            }
            _currentUserId = updatedMember.id;
            _authenticatedUser = updatedMember;
            _authenticatedRole = staffRoleById(updatedMember.roleId);
          } else {
            _currentUserId = serverUserId;
            _authenticatedUser = null;
            _authenticatedRole = null;
          }

          _isLoggedIn = true;
          notifyListeners();
          unawaited(
            recordAuditEvent(
              module: AuditModule.settings,
              action: 'auth.login_success',
              severity: AuditSeverity.info,
              entityType: 'Session',
              entityId: _currentUserId ?? '',
              entityLabel: trimmed,
              summary: 'Signed in online as $trimmed',
            ),
          );
          return true;
        } on ApiException catch (error) {
          if (error.status == 401) {
            _lastAuthError = 'invalid_password';
          } else {
            _lastAuthError = error.message;
          }
          unawaited(
            recordAuditEvent(
              module: AuditModule.settings,
              action: 'auth.login_failed',
              severity: AuditSeverity.critical,
              entityType: 'Session',
              entityLabel: trimmed,
              summary:
                  'Failed sign-in attempt for $trimmed (${_lastAuthError ?? 'error'})',
              actorIdOverride: trimmed,
              actorNameOverride: trimmed,
              actorRoleOverride: 'Unauthenticated',
            ),
          );
          return false;
        } catch (error) {
          _lastAuthError =
              'Unable to reach the server. Check your internet connection and try again.';
          unawaited(
            recordAuditEvent(
              module: AuditModule.settings,
              action: 'auth.login_failed',
              severity: AuditSeverity.critical,
              entityType: 'Session',
              entityLabel: trimmed,
              summary: 'Failed sign-in attempt for $trimmed (network_error)',
              actorIdOverride: trimmed,
              actorNameOverride: trimmed,
              actorRoleOverride: 'Unauthenticated',
            ),
          );
          return false;
        }
      }

      _lastAuthError = 'user_not_found';
      unawaited(
        recordAuditEvent(
          module: AuditModule.settings,
          action: 'auth.login_failed',
          severity: AuditSeverity.critical,
          entityType: 'Session',
          entityLabel: trimmed,
          summary: 'Failed sign-in attempt for unknown user $trimmed',
          actorIdOverride: trimmed,
          actorNameOverride: trimmed,
          actorRoleOverride: 'Unauthenticated',
        ),
      );
      return false;
    }

    if (!member.hasLogin || !member.isActive) {
      _lastAuthError = 'account_inactive';
      unawaited(
        recordAuditEvent(
          module: AuditModule.settings,
          action: 'auth.login_failed',
          severity: AuditSeverity.critical,
          entityType: 'Session',
          entityId: member.id,
          entityLabel: member.name,
          summary: 'Blocked sign-in to inactive account ${member.name}',
          actorIdOverride: member.id,
          actorNameOverride: member.name,
          actorRoleOverride: 'Blocked',
        ),
      );
      return false;
    }

    final valid =
        _verifyPassword(password, member.passwordSalt, member.passwordHash);
    if (!valid) {
      // The cached local hash can be missing or stale (for example when a
      // server pull replaced it with a non-verifiable placeholder). Before
      // rejecting the sign-in, verify the entered credentials online so the
      // device recovers and caches a usable hash for offline logins.
      final api = cloudApi;
      if (api != null) {
        final candidates = <String>{
          trimmed,
          if (member.phone.trim().isNotEmpty)
            member.phone.trim().replaceAll(RegExp(r'\s+'), ''),
          if (member.username.trim().isNotEmpty) member.username.trim(),
        };
        var authenticated = false;
        var networkError = false;
        var rateLimitedMessage = '';
        for (final candidate in candidates) {
          try {
            await api.authenticate(
              phone: candidate,
              password: password,
              register: false,
            );
            authenticated = true;
            break;
          } on ApiException catch (error) {
            if (error.status == 401 || error.status == 422) {
              continue;
            }
            if (error.status == 429) {
              rateLimitedMessage = error.message;
            }
            networkError = error.status >= 500;
            break;
          } catch (_) {
            networkError = true;
            break;
          }
        }

        if (authenticated) {
          await _database.saveSyncSession(
            endpoint: api.baseUrl,
            token: api.token ?? '',
            user: api.user,
          );
          final serverStoreId = (api.user['store_id'] as String?)?.trim() ?? '';
          if (serverStoreId.isNotEmpty &&
              !api.isOwner &&
              serverStoreId != _activeStoreId) {
            _activeStoreId = serverStoreId;
            await _saveUiConfig();
          }
          if (_cloudApi != null) {
            await _cloudApi!.switchStoreScope(_activeStoreId);
            _cloudApi!.onSynced = () {
              if (!_disposed && _isInitialized) {
                reloadFromLocal();
              }
            };
            _cloudApi!.startAutoSync();
          }
          await refreshFromServer();
          final credentials = _hashPassword(password);
          final currentMember = member;
          final refreshed = _staffMembers.firstWhere(
            (s) => s.id == currentMember.id,
            orElse: () => currentMember,
          );
          final updatedMember = refreshed.copyWith(
            passwordHash: credentials.hash,
            passwordSalt: credentials.salt,
            updatedAt: DateTime.now().toIso8601String(),
          );
          final idx = _staffMembers.indexWhere((s) => s.id == updatedMember.id);
          if (idx != -1) {
            _staffMembers[idx] = updatedMember;
          }
          await _database.cacheStaffMemberLocal({
            ..._staffMemberToMap(updatedMember),
            'store_id': _activeStoreId,
          });
          _isLoggedIn = true;
          _currentUserId = updatedMember.id;
          _authenticatedUser = updatedMember;
          _authenticatedRole = staffRoleById(updatedMember.roleId);
          notifyListeners();
          unawaited(
            recordAuditEvent(
              module: AuditModule.settings,
              action: 'auth.login_success',
              severity: AuditSeverity.info,
              entityType: 'Session',
              entityId: updatedMember.id,
              entityLabel: updatedMember.name,
              summary: 'Signed in online as ${updatedMember.name}',
            ),
          );
          return true;
        }

        _lastAuthError = rateLimitedMessage.isNotEmpty
            ? rateLimitedMessage
            : networkError
                ? 'Unable to reach the server. Check your internet connection and try again.'
                : 'invalid_password';
      } else {
        _lastAuthError = 'invalid_password';
      }
      unawaited(
        recordAuditEvent(
          module: AuditModule.settings,
          action: 'auth.login_failed',
          severity: AuditSeverity.critical,
          entityType: 'Session',
          entityId: member.id,
          entityLabel: member.name,
          summary: 'Incorrect password entered for ${member.name}',
          actorIdOverride: member.id,
          actorNameOverride: member.name,
          actorRoleOverride: 'Unauthenticated',
        ),
      );
      return false;
    }

    if (!member.passwordHash.startsWith(r'pbkdf2_sha256$')) {
      final upgradedCredentials = _hashPassword(password);
      final upgradedMember = member.copyWith(
        passwordHash: upgradedCredentials.hash,
        passwordSalt: upgradedCredentials.salt,
        updatedAt: DateTime.now().toIso8601String(),
      );
      final memberIndex =
          _staffMembers.indexWhere((s) => s.id == upgradedMember.id);
      if (memberIndex != -1) {
        _staffMembers[memberIndex] = upgradedMember;
      }
      await _database.cacheStaffMemberLocal({
        ..._staffMemberToMap(upgradedMember),
        'store_id': _activeStoreId,
      });
    }

    StaffRoleData? resolvedRole = staffRoleById(member.roleId);
    if (matchedCrossStoreId != null &&
        matchedCrossStoreId.isNotEmpty &&
        matchedCrossStoreId != _activeStoreId) {
      try {
        final crossRoles = (await _database.loadStaffRoles(matchedCrossStoreId))
            .map(_staffRoleFromMap)
            .toList();
        for (final r in crossRoles) {
          if (r.id == member.roleId) {
            resolvedRole = r;
            break;
          }
        }
      } catch (_) {}
      final isBranchAdmin = resolvedRole?.isOwnerAdmin ?? false;
      // Branch-level staff (cashiers/managers) sign straight into their assigned
      // store; store admins keep working in whichever store is active.
      if (!isBranchAdmin || _staffMembers.isEmpty) {
        _activeStoreId = matchedCrossStoreId;
        final db = _database;
        if (db is PosHybridDatabase) {
          await db.switchStoreScope(_activeStoreId);
        }
        if (_cloudApi != null) {
          await _cloudApi!.switchStoreScope(_activeStoreId);
        }
        await _saveUiConfig();
        await reloadFromLocal(preserveCart: false);
      }
    }

    _isLoggedIn = true;
    _currentUserId = member.id;
    _authenticatedUser = member;
    _authenticatedRole = resolvedRole;
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'auth.login_success',
        severity: AuditSeverity.info,
        entityType: 'Session',
        entityId: member.id,
        entityLabel: member.name,
        summary: 'Signed in as ${member.name}',
      ),
    );

    // Refresh cloud token and pull updates in the background after entering
    // the workspace so offline-capable logins succeed instantaneously.
    final api = cloudApi;
    if (api != null) {
      unawaited(
        _syncCloudLoginInBackground(
          api: api,
          member: member,
          identifier: trimmed,
          password: password,
        ),
      );
    }

    return true;
  }

  Future<void> _syncCloudLoginInBackground({
    required PhpApiClient api,
    required StaffMemberData member,
    required String identifier,
    required String password,
  }) async {
    final candidates = <String>{
      if (_normalizeUsername(member.username).isNotEmpty)
        _normalizeUsername(member.username),
      if (member.phone.trim().isNotEmpty)
        member.phone.trim().replaceAll(RegExp(r'\s+'), ''),
      identifier,
    };
    var authenticated = false;
    for (final candidate in candidates) {
      if (_disposed || !_isLoggedIn || _currentUserId != member.id) return;
      try {
        await api.authenticate(
          phone: candidate,
          password: password,
          register: false,
        );
        authenticated = true;
        break;
      } on ApiException catch (error) {
        if (error.status == 401 || error.status == 422) {
          continue;
        }
        return;
      } catch (_) {
        return;
      }
    }
    if (!authenticated ||
        _disposed ||
        !_isLoggedIn ||
        _currentUserId != member.id) {
      return;
    }
    try {
      await _database.saveSyncSession(
        endpoint: api.baseUrl,
        token: api.token ?? '',
        user: api.user,
      );
      if (_disposed || !_isLoggedIn || _currentUserId != member.id) return;
      await refreshFromServer();
      if (_disposed || !_isLoggedIn || _currentUserId != member.id) return;
      final serverUserId = api.user['id'] as String?;
      final resolved = _staffMembers.firstWhere(
        (s) => s.id == member.id,
        orElse: () =>
            _findStaffMatch(identifier, serverUserId: serverUserId) ?? member,
      );
      _currentUserId = resolved.id;
      if (!resolved.passwordHash.startsWith(r'pbkdf2_sha256$')) {
        final credentials = _hashPassword(password);
        final cachedMember = resolved.copyWith(
          passwordHash: credentials.hash,
          passwordSalt: credentials.salt,
          updatedAt: DateTime.now().toIso8601String(),
        );
        final resolvedIdx =
            _staffMembers.indexWhere((s) => s.id == cachedMember.id);
        if (resolvedIdx != -1) {
          _staffMembers[resolvedIdx] = cachedMember;
        }
        await _database.cacheStaffMemberLocal({
          ..._staffMemberToMap(cachedMember),
          'store_id': _activeStoreId,
        });
      }
      notifyListeners();
    } catch (_) {
      // Keep verified local session if background sync refresh fails.
    }
  }

  /// Live server-first registration for the business owner using a verified
  /// backend OTP token. Never creates a local-only account if the server fails.
  Future<bool> registerLive({
    required String name,
    required String phone,
    required String password,
    required String otpToken,
    String storeName = '',
  }) async {
    _lastAuthError = null;
    final cleanPhone = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _lastAuthError = 'phone_required';
      return false;
    }
    if (password.length < 6) {
      _lastAuthError = 'invalid_password';
      return false;
    }
    if (otpToken.trim().isEmpty) {
      _lastAuthError = 'otp_required';
      return false;
    }

    var api = cloudApi;
    if (api == null) {
      api = PhpApiClient();
      _cloudApi = PosHybridDatabase(api);
    }

    try {
      await api.authenticate(
        phone: cleanPhone,
        password: password,
        register: true,
        name: name.trim(),
        storeName: storeName.trim(),
        otpToken: otpToken.trim(),
      );
      await _database.saveSyncSession(
        endpoint: api.baseUrl,
        token: api.token ?? '',
        user: api.user,
      );
      if (_cloudApi != null) {
        _cloudApi!.storeId = _activeStoreId;
        _cloudApi!.onSynced = () {
          if (!_disposed && _isInitialized) {
            reloadFromLocal();
          }
        };
        _cloudApi!.startAutoSync();
      }
      await refreshFromServer();

      // Cache local password hash on the server-created owner staff record so
      // offline re-login works if the shop later loses internet connectivity.
      final serverUserId = api.user['id'] as String?;
      final expectedStaffId =
          serverUserId != null ? 'staff-$serverUserId' : null;
      StaffMemberData? ownerMember;
      for (final staff in _staffMembers) {
        if ((expectedStaffId != null && staff.id == expectedStaffId) ||
            staff.phone.trim().replaceAll(RegExp(r'\s+'), '').endsWith(
                cleanPhone.length > 9
                    ? cleanPhone.substring(cleanPhone.length - 9)
                    : cleanPhone)) {
          ownerMember = staff;
          break;
        }
      }
      if (ownerMember != null) {
        final credentials = _hashPassword(password);
        final updatedOwner = ownerMember.copyWith(
          passwordHash: credentials.hash,
          passwordSalt: credentials.salt,
          updatedAt: DateTime.now().toIso8601String(),
        );
        final idx = _staffMembers.indexWhere((s) => s.id == updatedOwner.id);
        if (idx != -1) {
          _staffMembers[idx] = updatedOwner;
          await _database.cacheStaffMemberLocal({
            ..._staffMemberToMap(updatedOwner),
            'store_id': _activeStoreId,
          });
        }
        _currentUserId = updatedOwner.id;
        _authenticatedUser = updatedOwner;
        _authenticatedRole = staffRoleById(updatedOwner.roleId);
      } else {
        _currentUserId = serverUserId;
        _authenticatedUser = null;
        _authenticatedRole = null;
      }

      _isLoggedIn = true;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      if (error.status == 409) {
        _lastAuthError = 'phone_taken';
      } else {
        _lastAuthError = error.message;
      }
      return false;
    } catch (_) {
      _lastAuthError =
          'Imeshindwa kuwasiliana na seva. Hakikisha una intaneti na ujaribu tena.';
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String phone,
    required String password,
    String? roleId,
    String? username,
  }) async {
    _lastAuthError = null;
    final cleanPhone = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _lastAuthError = 'phone_required';
      return false;
    }
    if (password.length < 6) {
      _lastAuthError = 'invalid_password';
      return false;
    }

    // Check if phone already registered
    for (final staff in _staffMembers) {
      final existingPhone = staff.phone.trim().replaceAll(RegExp(r'\s+'), '');
      if (existingPhone.isNotEmpty && existingPhone == cleanPhone) {
        _lastAuthError = 'phone_taken';
        return false;
      }
    }

    // Auto-assign owner role if available or first role
    final chosenRoleId = roleId ??
        (_staffRoles.any((r) => r.id == 'owner')
            ? 'owner'
            : (_staffRoles.isNotEmpty ? _staffRoles.first.id : 'owner'));

    final generatedUsername = (username != null && username.trim().isNotEmpty)
        ? username.trim()
        : cleanPhone;

    final created = await addStaffMember(
      name: name.trim(),
      phone: cleanPhone,
      roleId: chosenRoleId,
      username: generatedUsername,
      password: password,
    );

    _isLoggedIn = true;
    _currentUserId = created.id;
    _authenticatedUser = created;
    _authenticatedRole = staffRoleById(created.roleId);
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'auth.login_success',
        severity: AuditSeverity.info,
        entityType: 'Session',
        entityId: created.id,
        entityLabel: created.name,
        summary: 'Signed in as ${created.name}',
      ),
    );
    return true;
  }

  Future<bool> changeCurrentUserPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _lastAuthError = null;
    if (newPassword.length < 6) {
      _lastAuthError = 'password_too_short';
      return false;
    }

    StaffMemberData? member;
    final activeId = _currentUserId ?? currentUserId;
    if (activeId != null) {
      for (final staff in _staffMembers) {
        if (staff.id == activeId) {
          member = staff;
          break;
        }
      }
    }
    if (member == null) {
      final phone = profile.contactNumber.trim().replaceAll(RegExp(r'\s+'), '');
      if (phone.isNotEmpty) {
        for (final staff in _staffMembers) {
          final staffPhone = staff.phone.trim().replaceAll(RegExp(r'\s+'), '');
          if (staffPhone.isNotEmpty &&
              (staffPhone == phone ||
                  staffPhone.endsWith(phone) ||
                  phone.endsWith(staffPhone))) {
            member = staff;
            break;
          }
        }
      }
    }

    if (member == null || !member.hasPassword) {
      _lastAuthError = 'user_not_found';
      return false;
    }
    if (!_verifyPassword(
      currentPassword,
      member.passwordSalt,
      member.passwordHash,
    )) {
      _lastAuthError = 'current_password_incorrect';
      return false;
    }

    final credentials = _hashPassword(newPassword);
    final updated = member.copyWith(
      passwordHash: credentials.hash,
      passwordSalt: credentials.salt,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await saveStaffMember(updated, cloudPassword: newPassword);
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'auth.password_changed',
        severity: AuditSeverity.critical,
        entityType: 'Staff Password',
        entityId: member.id,
        entityLabel: member.name,
        summary: 'Changed password for ${member.name}',
      ),
    );
    return true;
  }

  Future<bool> resetPassword({
    required String phone,
    required String newPassword,
  }) async {
    _lastAuthError = null;
    final cleanPhone = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _lastAuthError = 'phone_required';
      return false;
    }
    if (newPassword.length < 6) {
      _lastAuthError = 'invalid_password';
      return false;
    }

    StaffMemberData? member;
    int index = -1;
    for (int i = 0; i < _staffMembers.length; i++) {
      final staffPhone =
          _staffMembers[i].phone.trim().replaceAll(RegExp(r'\s+'), '');
      if (staffPhone.isNotEmpty &&
          (staffPhone == cleanPhone ||
              staffPhone.endsWith(cleanPhone) ||
              cleanPhone.endsWith(staffPhone))) {
        member = _staffMembers[i];
        index = i;
        break;
      }
    }

    if (member == null || index == -1) {
      _lastAuthError = 'user_not_found';
      return false;
    }

    final credentials = _hashPassword(newPassword);
    final updated = member.copyWith(
      passwordHash: credentials.hash,
      passwordSalt: credentials.salt,
      updatedAt: DateTime.now().toIso8601String(),
    );

    await saveStaffMember(updated);

    // If cloud API is enabled, also update cloud password
    if (cloudApi != null) {
      try {
        await cloudApi!.put('staff', updated.id, _staffMemberToMap(updated));
      } catch (_) {}
    }

    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'auth.password_changed',
        severity: AuditSeverity.critical,
        entityType: 'Staff Password',
        entityId: member.id,
        entityLabel: member.name,
        summary: 'Reset password for ${member.name}',
      ),
    );
    return true;
  }

  bool _verifyStaffPin(String staffId, String pin) {
    final encoded = _storePreferences.staffPins[staffId];
    if (encoded == null || encoded.isEmpty) return false;
    final sep = encoded.indexOf('|');
    if (sep <= 0) return false;
    final salt = encoded.substring(0, sep);
    final hash = encoded.substring(sep + 1);
    return StaffCredentials.verifyPassword(pin.trim(), salt: salt, hash: hash);
  }

  /// Quickly switches the active register cashier by 4-6 digit PIN without
  /// signing out of the store or disconnecting cloud sync.
  Future<StaffMemberData?> switchCashierByPin(String pin) async {
    final trimmed = pin.trim();
    if (trimmed.isEmpty) return null;
    for (final member in _staffMembers) {
      if (!member.isActive) continue;
      if (_verifyStaffPin(member.id, trimmed)) {
        final prevName = currentUser?.name ?? 'Unknown';
        _currentUserId = member.id;
        _authenticatedUser = member;
        _authenticatedRole = staffRoleById(member.roleId);
        _isLoggedIn = true;
        _lastAuthError = null;
        notifyListeners();
        unawaited(
          recordAuditEvent(
            module: AuditModule.settings,
            action: 'auth.cashier_switched',
            severity: AuditSeverity.info,
            entityType: 'Session',
            entityId: member.id,
            entityLabel: member.name,
            summary: 'Switched register cashier from $prevName to ${member.name}',
          ),
        );
        return member;
      }
    }
    _lastAuthError = 'invalid_pin';
    return null;
  }

  /// Switches the active register operator to [staffId]. If the target staff
  /// member has a PIN configured, [pin] must match (unless [bypassPin] is true).
  Future<bool> switchCashier(
    String staffId, {
    String? pin,
    bool bypassPin = false,
  }) async {
    StaffMemberData? target;
    for (final member in _staffMembers) {
      if (member.id == staffId) {
        target = member;
        break;
      }
    }
    if (target == null || !target.isActive) {
      _lastAuthError = target == null ? 'user_not_found' : 'account_inactive';
      return false;
    }

    final targetRole = staffRoleById(target.roleId);
    final targetIsPrivileged = (targetRole?.isOwnerAdmin ?? false) ||
        (targetRole?.permissions.contains('Manage Staff') ?? false) ||
        (targetRole?.permissions.contains('System Settings') ?? false);
    final activeUser = currentUser;
    final activeRole = activeUser == null
        ? _authenticatedRole
        : (staffRoleById(activeUser.roleId) ?? _authenticatedRole);
    final currentIsAdmin = activeRole?.isOwnerAdmin ?? false;

    // Admins stay on the Admin interface rather than switching into a cashier.
    if (currentIsAdmin && target.id != activeUser?.id && !targetIsPrivileged) {
      _lastAuthError = 'admin_cannot_switch_to_cashier';
      return false;
    }

    final hasPin = (_storePreferences.staffPins[staffId] ?? '').isNotEmpty;
    // Cashiers cannot switch into a privileged Admin/Manager account without a PIN.
    if (!currentIsAdmin && targetIsPrivileged && !hasPin && !bypassPin) {
      _lastAuthError = 'pin_required';
      return false;
    }
    if (hasPin && !bypassPin) {
      if (pin == null || !_verifyStaffPin(staffId, pin)) {
        _lastAuthError = 'invalid_pin';
        return false;
      }
    }
    final prevName = currentUser?.name ?? 'Unknown';
    _currentUserId = target.id;
    _authenticatedUser = target;
    _authenticatedRole = staffRoleById(target.roleId);
    _isLoggedIn = true;
    _lastAuthError = null;
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'auth.cashier_switched',
        severity: AuditSeverity.info,
        entityType: 'Session',
        entityId: target.id,
        entityLabel: target.name,
        summary: 'Switched register cashier from $prevName to ${target.name}',
      ),
    );
    return true;
  }

  Future<void> logout() async {
    // Flush any pending outbox writes to the server BEFORE clearing session
    // so logging out never loses unsynced sales or inventory updates.
    final hybrid = _cloudApi;
    if (hybrid != null) {
      try {
        await hybrid.retryFailed();
        await hybrid.syncNow(pull: false);
      } catch (_) {}
    }
    final api = cloudApi;
    if (api != null) {
      try {
        await api.logout();
      } catch (_) {
        // Signing out must also work while the device is offline.
      }
    }
    final actor = currentUser;
    final actorName = actor?.name.trim() ?? '';
    await _database.clearSyncSession();
    await recordAuditEvent(
      module: AuditModule.settings,
      action: 'auth.logout',
      severity: AuditSeverity.info,
      entityType: 'Session',
      entityId: actor?.id ?? 'session',
      entityLabel: actorName.isNotEmpty ? actorName : 'Active Session',
      summary: actorName.isNotEmpty
          ? 'Signed out $actorName'
          : 'Signed out of active session',
      actorIdOverride: actor?.id,
      actorNameOverride: actor?.name,
    );
    // Keep the local-first database instance after logout. Replacing and
    // disposing it here can discard the in-memory staff credential cache
    // before the next sign-in, causing valid credentials to be rejected.
    // `api.logout()` above already clears the server token.
    _cloudApi?.stopAutoSync();
    if (!_hasInjectedDatabase) {
      _cloudApi ??= PosHybridDatabase(PhpApiClient(api?.baseUrl));
    }
    _isLoggedIn = false;
    _currentUserId = null;
    _authenticatedUser = null;
    _authenticatedRole = null;
    _lastAuthError = null;
    notifyListeners();
  }
}
