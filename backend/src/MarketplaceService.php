<?php
declare(strict_types=1);

/**
 * Consumer-facing Marketplace API connecting `aza_dashboard` (Aza Market) to
 * participating Aza POS shops:
 * - Real customer accounts (`marketplace_customers` & `marketplace_customer_tokens`)
 * - Create Account, Sign In, Sign Out, Change Password & SMS OTP Password Reset
 * - Synced profile, delivery addresses, saved favorites & live customer order history
 * - Public catalog discovery, incoming order queue with Aza POS push notifications,
 *   price alerts, and verified reviews
 */
final class MarketplaceService
{
    private bool $customerTablesEnsured = false;

    public function __construct(
        private Database $db,
        private NotificationService $notifications,
        private ?SmsService $sms = null,
        private array $config = []
    ) {
    }

    private function ensureCustomerTables(): void
    {
        if ($this->customerTablesEnsured) {
            return;
        }
        $this->db->execute(
            "CREATE TABLE IF NOT EXISTS marketplace_customers (
                id VARCHAR(64) PRIMARY KEY,
                name VARCHAR(200) NOT NULL,
                phone VARCHAR(32) NOT NULL UNIQUE,
                password_hash VARCHAR(255) NOT NULL,
                default_payment_method VARCHAR(32) NOT NULL DEFAULT 'mpesa',
                addresses_json MEDIUMTEXT,
                favorites_json MEDIUMTEXT,
                active INTEGER NOT NULL DEFAULT 1,
                created_at VARCHAR(32) NOT NULL,
                updated_at VARCHAR(32) NOT NULL
            )"
        );
        $this->db->execute(
            'CREATE TABLE IF NOT EXISTS marketplace_customer_tokens (
                token_hash VARCHAR(64) PRIMARY KEY,
                customer_id VARCHAR(64) NOT NULL,
                expires_at INTEGER NOT NULL,
                created_at VARCHAR(32) NOT NULL
            )'
        );
        $this->db->execute(
            'CREATE TABLE IF NOT EXISTS otp_verifications (
                phone VARCHAR(32) PRIMARY KEY,
                code_hash VARCHAR(64) NOT NULL,
                attempts INTEGER NOT NULL DEFAULT 0,
                expires_at INTEGER NOT NULL,
                created_at VARCHAR(32) NOT NULL
            )'
        );
        $this->customerTablesEnsured = true;
    }

    private function checkPassword(string $password): void
    {
        if (strlen($password) < 6 || strlen($password) > 72) {
            throw new ApiError(422, 'Password must be between 6 and 72 characters.');
        }
    }

    private function sanitizeAddresses(mixed $raw): array
    {
        if (!is_array($raw)) {
            return [];
        }
        $out = [];
        foreach (array_slice($raw, 0, 20) as $item) {
            if (!is_array($item)) {
                continue;
            }
            $street = trim((string) ($item['street'] ?? ''));
            $area = trim((string) ($item['area'] ?? ''));
            if ($street === '' && $area === '') {
                continue;
            }
            $out[] = [
                'id' => trim((string) ($item['id'] ?? ('addr-' . bin2hex(random_bytes(4))))),
                'label' => substr(trim((string) ($item['label'] ?? 'Home')) ?: 'Home', 0, 60),
                'area' => substr($area !== '' ? $area : $street, 0, 160),
                'street' => substr($street !== '' ? $street : $area, 0, 200),
                'instructions' => substr(trim((string) ($item['instructions'] ?? '')), 0, 240),
                'latitude' => isset($item['latitude']) && is_numeric($item['latitude']) ? (float) $item['latitude'] : -6.7748,
                'longitude' => isset($item['longitude']) && is_numeric($item['longitude']) ? (float) $item['longitude'] : 39.2485,
            ];
        }
        return $out;
    }

    private function sanitizeFavorites(mixed $raw): array
    {
        if (!is_array($raw)) {
            return ['shops' => [], 'products' => []];
        }
        $shops = [];
        foreach (array_slice((array) ($raw['shops'] ?? []), 0, 100) as $s) {
            $id = trim((string) $s);
            if ($id !== '' && strlen($id) <= 120) {
                $shops[$id] = true;
            }
        }
        $products = [];
        foreach (array_slice((array) ($raw['products'] ?? []), 0, 200) as $p) {
            $id = trim((string) $p);
            if ($id !== '' && strlen($id) <= 120) {
                $products[$id] = true;
            }
        }
        return [
            'shops' => array_keys($shops),
            'products' => array_keys($products),
        ];
    }

    private function sanitizePaymentMethod(mixed $raw): string
    {
        $val = strtolower(trim((string) ($raw ?? 'mpesa')));
        return in_array($val, ['mpesa', 'mobilemoney', 'card', 'cash'], true)
            ? ($val === 'mobilemoney' ? 'mobileMoney' : $val)
            : 'mpesa';
    }

    private function publicCustomer(array $row): array
    {
        $addresses = json_decode((string) ($row['addresses_json'] ?? '[]'), true);
        $favorites = json_decode((string) ($row['favorites_json'] ?? '{}'), true);
        return [
            'id' => (string) $row['id'],
            'name' => (string) $row['name'],
            'phone' => (string) $row['phone'],
            'default_payment_method' => (string) ($row['default_payment_method'] ?? 'mpesa'),
            'addresses' => is_array($addresses) ? $addresses : [],
            'favorites' => is_array($favorites)
                ? [
                    'shops' => array_values((array) ($favorites['shops'] ?? [])),
                    'products' => array_values((array) ($favorites['products'] ?? [])),
                ]
                : ['shops' => [], 'products' => []],
            'created_at' => (string) ($row['created_at'] ?? ''),
        ];
    }

    private function issueCustomerToken(array $customerRow): array
    {
        $this->ensureCustomerTables();
        $token = bin2hex(random_bytes(32));
        $tokenHours = max(24, (int) ($this->config['token_hours'] ?? 720));
        // Customer mobile sessions stay valid for at least 30 days unless revoked
        $ttlSeconds = max($tokenHours, 720) * 3600;
        $now = time();
        $expires = $now + $ttlSeconds;

        $this->db->execute('DELETE FROM marketplace_customer_tokens WHERE expires_at <= ?', [$now]);
        $this->db->execute(
            'INSERT INTO marketplace_customer_tokens (token_hash, customer_id, expires_at, created_at) VALUES (?, ?, ?, ?)',
            [hash('sha256', $token), $customerRow['id'], $expires, gmdate('c', $now)]
        );

        return [
            'data' => [
                'token' => $token,
                'expires_at' => $expires,
                'customer' => $this->publicCustomer($customerRow),
            ],
        ];
    }

    public function authenticateCustomer(string $token): array
    {
        $this->ensureCustomerTables();
        if (trim($token) === '') {
            throw new ApiError(401, 'Sign in to continue.');
        }
        $rows = $this->db->rows(
            'SELECT c.* FROM marketplace_customers c
             JOIN marketplace_customer_tokens t ON t.customer_id = c.id
             WHERE t.token_hash = ? AND t.expires_at > ? AND c.active = 1',
            [hash('sha256', $token), time()]
        );
        if ($rows === []) {
            throw new ApiError(401, 'Session expired. Please sign in again.');
        }
        return $rows[0];
    }

    private function tryAuthenticateCustomer(string $token): ?array
    {
        if (trim($token) === '') {
            return null;
        }
        try {
            return $this->authenticateCustomer($token);
        } catch (ApiError) {
            return null;
        }
    }

    public function registerCustomer(array $body): array
    {
        $this->ensureCustomerTables();
        if (isset($this->config['registration']) && !$this->config['registration']) {
            throw new ApiError(403, 'Account registration is currently disabled.');
        }

        $name = ApiValidator::text($body, 'name');
        $phone = ApiValidator::formatTanzanianPhone((string) ($body['phone'] ?? ''));
        $password = $body['password'] ?? '';
        if (!is_string($password)) {
            throw new ApiError(422, 'Enter a valid password.');
        }
        $this->checkPassword($password);

        $existing = $this->db->rows(
            'SELECT id FROM marketplace_customers WHERE phone = ?',
            [$phone]
        );
        if ($existing !== []) {
            throw new ApiError(409, 'An account with this phone number already exists. Please sign in.');
        }

        $addresses = $this->sanitizeAddresses($body['addresses'] ?? []);
        $favorites = $this->sanitizeFavorites($body['favorites'] ?? []);
        $paymentMethod = $this->sanitizePaymentMethod($body['default_payment_method'] ?? 'mpesa');

        $customerId = 'cust-' . bin2hex(random_bytes(14));
        $now = gmdate('c');
        $hash = password_hash($password, PASSWORD_DEFAULT);

        $this->db->execute(
            'INSERT INTO marketplace_customers (id, name, phone, password_hash, default_payment_method, addresses_json, favorites_json, active, created_at, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)',
            [
                $customerId,
                $name,
                $phone,
                $hash,
                $paymentMethod,
                json_encode($addresses, JSON_UNESCAPED_UNICODE),
                json_encode($favorites, JSON_UNESCAPED_UNICODE),
                $now,
                $now,
            ]
        );

        $createdRow = $this->db->rows('SELECT * FROM marketplace_customers WHERE id = ?', [$customerId])[0];
        return $this->issueCustomerToken($createdRow);
    }

    public function loginCustomer(array $body): array
    {
        $this->ensureCustomerTables();
        $rawPhone = trim((string) ($body['phone'] ?? $body['username'] ?? ''));
        $password = $body['password'] ?? '';
        if ($rawPhone === '' || !is_string($password) || $password === '') {
            throw new ApiError(422, 'Enter your phone number and password.');
        }
        $phone = ApiValidator::formatTanzanianPhone($rawPhone);

        $rows = $this->db->rows(
            'SELECT * FROM marketplace_customers WHERE phone = ? AND active = 1',
            [$phone]
        );

        if ($rows !== []) {
            if (!password_verify($password, (string) $rows[0]['password_hash'])) {
                throw new ApiError(401, 'Invalid phone number or password.');
            }
            return $this->issueCustomerToken($rows[0]);
        }

        // Ecosystem bridge: if user already holds an active Aza account with this
        // phone & password, link them into `marketplace_customers` without creating a new store.
        $posUsers = $this->db->rows(
            'SELECT * FROM users WHERE (email = ? OR email = ?) AND active = 1',
            [$phone, $phone . '@trackmauzo.app']
        );
        $dummyHash = '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.';
        $posHash = (string) ($posUsers[0]['password_hash'] ?? $dummyHash);
        if ($posUsers === [] || !password_verify($password, $posHash)) {
            throw new ApiError(401, 'Invalid phone number or password.');
        }

        $customerId = 'cust-' . bin2hex(random_bytes(14));
        $now = gmdate('c');
        $name = trim((string) ($posUsers[0]['name'] ?? 'Aza Customer')) ?: 'Aza Customer';
        $this->db->execute(
            'INSERT INTO marketplace_customers (id, name, phone, password_hash, default_payment_method, addresses_json, favorites_json, active, created_at, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)',
            [$customerId, $name, $phone, $posHash, 'mpesa', '[]', '{"shops":[],"products":[]}', $now, $now]
        );
        $bridged = $this->db->rows('SELECT * FROM marketplace_customers WHERE id = ?', [$customerId])[0];
        return $this->issueCustomerToken($bridged);
    }

    public function customerMe(string $token): array
    {
        $customer = $this->authenticateCustomer($token);
        return ['data' => ['customer' => $this->publicCustomer($customer)]];
    }

    public function logoutCustomer(string $token): array
    {
        $this->ensureCustomerTables();
        if (trim($token) !== '') {
            $this->db->execute(
                'DELETE FROM marketplace_customer_tokens WHERE token_hash = ?',
                [hash('sha256', $token)]
            );
        }
        return ['data' => ['logged_out' => true]];
    }

    public function updateCustomerProfile(string $token, array $body): array
    {
        $customer = $this->authenticateCustomer($token);
        $name = isset($body['name']) && trim((string) $body['name']) !== ''
            ? ApiValidator::text($body, 'name')
            : (string) $customer['name'];
        $paymentMethod = isset($body['default_payment_method'])
            ? $this->sanitizePaymentMethod($body['default_payment_method'])
            : (string) ($customer['default_payment_method'] ?? 'mpesa');

        $addressesJson = array_key_exists('addresses', $body)
            ? json_encode($this->sanitizeAddresses($body['addresses']), JSON_UNESCAPED_UNICODE)
            : (string) ($customer['addresses_json'] ?? '[]');
        $favoritesJson = array_key_exists('favorites', $body)
            ? json_encode($this->sanitizeFavorites($body['favorites']), JSON_UNESCAPED_UNICODE)
            : (string) ($customer['favorites_json'] ?? '{"shops":[],"products":[]}');

        $now = gmdate('c');
        $this->db->execute(
            'UPDATE marketplace_customers
             SET name = ?, default_payment_method = ?, addresses_json = ?, favorites_json = ?, updated_at = ?
             WHERE id = ?',
            [$name, $paymentMethod, $addressesJson, $favoritesJson, $now, $customer['id']]
        );
        $updated = $this->db->rows('SELECT * FROM marketplace_customers WHERE id = ?', [$customer['id']])[0];
        return ['data' => ['customer' => $this->publicCustomer($updated)]];
    }

    public function changeCustomerPassword(string $token, array $body): array
    {
        $customer = $this->authenticateCustomer($token);
        $current = $body['current_password'] ?? '';
        $next = $body['new_password'] ?? '';
        if (!is_string($current) || !is_string($next)) {
            throw new ApiError(422, 'Provide your current password and new password.');
        }
        if (!password_verify($current, (string) $customer['password_hash'])) {
            throw new ApiError(401, 'Current password is incorrect.');
        }
        $this->checkPassword($next);
        $this->db->execute(
            'UPDATE marketplace_customers SET password_hash = ?, updated_at = ? WHERE id = ?',
            [password_hash($next, PASSWORD_DEFAULT), gmdate('c'), $customer['id']]
        );
        return ['data' => ['updated' => true]];
    }

    public function sendCustomerOtp(array $body): array
    {
        $this->ensureCustomerTables();
        $phone = ApiValidator::formatTanzanianPhone((string) ($body['phone'] ?? ''));
        $rows = $this->db->rows(
            'SELECT id FROM marketplace_customers WHERE phone = ? AND active = 1',
            [$phone]
        );
        if ($rows === []) {
            throw new ApiError(404, 'No Aza Market account found with this phone number.');
        }

        $now = time();
        $existing = $this->db->rows('SELECT created_at, expires_at FROM otp_verifications WHERE phone = ?', [$phone]);
        if ($existing !== []) {
            $createdTs = strtotime((string) ($existing[0]['created_at'] ?? ''));
            $sentAt = $createdTs !== false ? $createdTs : ((int) $existing[0]['expires_at'] - 600);
            if (($now - $sentAt) < 60) {
                throw new ApiError(429, 'Please wait 60 seconds before requesting another code.');
            }
        }

        $code = (string) random_int(100000, 999999);
        $hash = hash('sha256', 'mkt:' . $phone . ':' . $code);
        $this->db->execute('DELETE FROM otp_verifications WHERE phone = ? OR expires_at < ?', [$phone, $now]);
        $this->db->execute(
            'INSERT INTO otp_verifications (phone, code_hash, attempts, expires_at, created_at) VALUES (?, ?, 0, ?, ?)',
            [$phone, $hash, $now + 600, gmdate('c', $now)]
        );

        if ($this->sms === null || !$this->sms->send($phone, "Your Aza Market verification code is $code. Do not share this code.")) {
            $this->db->execute('DELETE FROM otp_verifications WHERE phone = ?', [$phone]);
            throw new ApiError(502, 'Could not send verification SMS. Check your phone number and try again.');
        }

        return [
            'data' => [
                'sent' => true,
                'phone' => $phone,
                'expires_in' => 600,
            ],
        ];
    }

    public function verifyCustomerOtp(array $body): array
    {
        $this->ensureCustomerTables();
        $phone = ApiValidator::formatTanzanianPhone((string) ($body['phone'] ?? ''));
        $code = trim((string) ($body['code'] ?? ''));
        if (strlen($code) !== 6 || !ctype_digit($code)) {
            throw new ApiError(422, 'Enter the 6-digit verification code.');
        }

        $rows = $this->db->rows(
            'SELECT * FROM otp_verifications WHERE phone = ? AND expires_at > ?',
            [$phone, time()]
        );
        if ($rows === []) {
            throw new ApiError(404, 'Verification code expired or not found. Request a new code.');
        }
        $row = $rows[0];
        $expected = hash('sha256', 'mkt:' . $phone . ':' . $code);
        if (!hash_equals((string) $row['code_hash'], $expected)) {
            $attempts = (int) $row['attempts'] + 1;
            if ($attempts >= 5) {
                $this->db->execute('DELETE FROM otp_verifications WHERE phone = ?', [$phone]);
                throw new ApiError(429, 'Too many failed attempts. Request a new code.');
            }
            $this->db->execute('UPDATE otp_verifications SET attempts = ? WHERE phone = ?', [$attempts, $phone]);
            throw new ApiError(422, 'Invalid verification code.');
        }

        $resetToken = bin2hex(random_bytes(24));
        $this->db->execute(
            'UPDATE otp_verifications SET code_hash = ?, attempts = 0, expires_at = ? WHERE phone = ?',
            [hash('sha256', 'mkt-verified:' . $resetToken), time() + 900, $phone]
        );

        return [
            'data' => [
                'verified' => true,
                'phone' => $phone,
                'reset_token' => $resetToken,
            ],
        ];
    }

    public function resetCustomerPassword(array $body): array
    {
        $this->ensureCustomerTables();
        $phone = ApiValidator::formatTanzanianPhone((string) ($body['phone'] ?? ''));
        $resetToken = trim((string) ($body['reset_token'] ?? ''));
        $newPassword = $body['new_password'] ?? '';
        if (!is_string($newPassword)) {
            throw new ApiError(422, 'Enter a valid new password.');
        }
        $this->checkPassword($newPassword);

        $rows = $this->db->rows(
            'SELECT * FROM otp_verifications WHERE phone = ? AND expires_at > ?',
            [$phone, time()]
        );
        if ($rows === [] || !hash_equals((string) $rows[0]['code_hash'], hash('sha256', 'mkt-verified:' . $resetToken))) {
            throw new ApiError(401, 'Invalid or expired password reset session.');
        }

        $this->db->execute('DELETE FROM otp_verifications WHERE phone = ?', [$phone]);
        $updated = $this->db->execute(
            'UPDATE marketplace_customers SET password_hash = ?, updated_at = ? WHERE phone = ? AND active = 1',
            [password_hash($newPassword, PASSWORD_DEFAULT), gmdate('c'), $phone]
        );
        if ($updated === 0) {
            throw new ApiError(404, 'Customer account not found.');
        }

        return ['data' => ['success' => true, 'phone' => $phone]];
    }

    public function listCustomerOrders(string $token): array
    {
        $customer = $this->authenticateCustomer($token);
        $phone = (string) $customer['phone'];
        $localZero = str_starts_with($phone, '255') ? ('0' . substr($phone, 3)) : $phone;
        $plusFmt = '+' . $phone;

        $rows = $this->db->rows(
            'SELECT o.*, s.name AS store_name
             FROM marketplace_orders o
             LEFT JOIN stores s ON s.id = o.store_id
             WHERE o.customer_phone IN (?, ?, ?)
             ORDER BY o.created_at DESC
             LIMIT 100',
            [$phone, $localZero, $plusFmt]
        );

        $orders = [];
        foreach ($rows as $row) {
            $items = json_decode((string) ($row['items_json'] ?? '[]'), true);
            $orders[] = [
                'id' => (string) $row['id'],
                'store_id' => (string) $row['store_id'],
                'store_name' => trim((string) ($row['store_name'] ?? '')) !== ''
                    ? (string) $row['store_name']
                    : 'Aza POS Shop',
                'customer_phone' => (string) $row['customer_phone'],
                'customer_name' => (string) $row['customer_name'],
                'fulfilment' => (string) $row['fulfilment'],
                'payment_method' => (string) $row['payment_method'],
                'delivery_address' => (string) ($row['delivery_address'] ?? ''),
                'status' => (string) $row['status'],
                'subtotal_tzs' => (int) round(((int) $row['subtotal_cents']) / 100),
                'delivery_fee_tzs' => (int) round(((int) $row['delivery_fee_cents']) / 100),
                'total_tzs' => (int) round(((int) $row['total_cents']) / 100),
                'items' => is_array($items) ? $items : [],
                'created_at' => (string) $row['created_at'],
                'updated_at' => (string) $row['updated_at'],
            ];
        }

        return ['data' => ['orders' => $orders, 'server_time' => gmdate('c')]];
    }

    public function listShops(): array
    {
        $stores = $this->db->rows('SELECT id, name, created_at FROM stores ORDER BY name ASC');
        $result = [];
        foreach ($stores as $store) {
            $storeId = (string) $store['id'];
            $profile = $this->storeProfile($storeId);
            $prefs = $this->storePreferences($storeId);

            $marketplaceEnabled = $this->boolVal(
                $profile['marketplace_enabled'] ?? $prefs['marketplaceEnabled'] ?? true,
                true
            );
            if (!$marketplaceEnabled) {
                continue;
            }

            $storeStatus = strtolower(trim((string) ($profile['store_status'] ?? $prefs['storeAvailability'] ?? 'open')));
            if (!in_array($storeStatus, ['open', 'busy', 'closed'], true)) {
                $storeStatus = 'open';
            }

            $countRows = $this->db->rows(
                'SELECT COUNT(*) AS cnt FROM products WHERE store_id = ? AND stock_count > 0',
                [$storeId]
            );
            $reviewRows = $this->db->rows(
                'SELECT AVG(rating) AS avg_rating, COUNT(*) AS cnt FROM marketplace_reviews WHERE store_id = ?',
                [$storeId]
            );
            $reviewCount = (int) ($reviewRows[0]['cnt'] ?? 0);
            $avgRating = $reviewCount > 0 ? round((float) $reviewRows[0]['avg_rating'], 1) : 4.8;

            $weekdayOpen = trim((string) ($profile['weekday_open'] ?? ''));
            $weekdayClose = trim((string) ($profile['weekday_close'] ?? ''));
            $openHours = ((int) ($profile['open_24_hours'] ?? 0)) === 1
                ? 'Open 24 Hours'
                : ($weekdayOpen !== '' && $weekdayClose !== ''
                    ? $weekdayOpen . ' - ' . $weekdayClose
                    : '07:30 - 21:30');

            $prepMin = (int) ($profile['prep_time_minutes'] ?? $prefs['prepTimeMinutes'] ?? 20);
            if ($prepMin < 5) {
                $prepMin = 20;
            }
            $deliveryFee = (int) ($profile['delivery_fee_tzs'] ?? $prefs['deliveryFeeTzs'] ?? 2500);
            $freeOver = (int) ($profile['free_delivery_over_tzs'] ?? $prefs['freeDeliveryOverTzs'] ?? 0);
            $address = trim((string) ($profile['physical_address'] ?? ''));
            $area = trim((string) ($profile['service_area'] ?? $prefs['serviceArea'] ?? ''));
            if ($area === '') {
                $area = $address !== '' ? $address : 'Dar es Salaam';
            }

            $result[] = [
                'id' => $storeId,
                'name' => trim((string) ($profile['store_name'] ?? '')) !== ''
                    ? (string) $profile['store_name']
                    : (string) $store['name'],
                'area' => $area,
                'address' => $address !== '' ? $address : $area,
                'business_type' => (string) ($profile['business_type'] ?? $prefs['businessType'] ?? 'retail'),
                'category' => (string) ($profile['business_category'] ?? 'Retail & Mini-Mart'),
                'tagline' => (string) ($profile['store_tagline'] ?? $prefs['storeTagline'] ?? ''),
                'phone' => (string) ($profile['contact_number'] ?? ''),
                'cover_url' => (string) ($profile['cover_url'] ?? $profile['logo_url'] ?? ''),
                'store_status' => $storeStatus,
                'is_open' => $storeStatus === 'open',
                'open_hours' => $openHours,
                'delivery_fee_tzs' => max(0, $deliveryFee),
                'free_delivery_over_tzs' => $freeOver > 0 ? $freeOver : null,
                'supports_delivery' => $this->boolVal(
                    $profile['supports_delivery'] ?? $prefs['supportsDelivery'] ?? true,
                    true
                ),
                'supports_pickup' => $this->boolVal(
                    $profile['supports_pickup'] ?? $prefs['supportsPickup'] ?? true,
                    true
                ),
                'supports_dine_in' => $this->boolVal(
                    $profile['supports_dine_in'] ?? $prefs['supportsDineInOrBooking'] ?? false,
                    false
                ),
                'prep_time_minutes' => $prepMin,
                'eta_minutes' => $prepMin . '-' . ($prepMin + 15) . ' min',
                'in_stock_count' => (int) ($countRows[0]['cnt'] ?? 0),
                'rating' => $avgRating,
                'review_count' => $reviewCount,
                'latitude' => isset($profile['latitude']) ? (float) $profile['latitude'] : -6.7685,
                'longitude' => isset($profile['longitude']) ? (float) $profile['longitude'] : 39.2570,
            ];
        }
        return ['data' => ['shops' => $result, 'server_time' => gmdate('c')]];
    }

    public function listCatalog(?string $query = null): array
    {
        $shops = $this->listShops()['data']['shops'];
        $onlineStoreIds = [];
        foreach ($shops as $shop) {
            $onlineStoreIds[(string) $shop['id']] = true;
        }
        $rows = $this->db->rows(
            'SELECT store_id, code, stock_count, price_cents, payload FROM products ORDER BY store_id ASC, code ASC'
        );
        $q = strtolower(trim((string) ($query ?? '')));
        $listings = [];
        foreach ($rows as $row) {
            $storeId = (string) $row['store_id'];
            if (!isset($onlineStoreIds[$storeId])) {
                continue;
            }
            $payload = json_decode((string) $row['payload'], true);
            if (!is_array($payload)) {
                $payload = [];
            }
            $catData = is_array($payload['category_data'] ?? null)
                ? $payload['category_data']
                : (is_array($payload['categoryData'] ?? null) ? $payload['categoryData'] : []);
            $listedOnline = $this->boolVal(
                $catData['marketplace_listed'] ?? $payload['marketplace_listed'] ?? true,
                true
            );
            if (!$listedOnline) {
                continue;
            }
            $trackStock = $this->boolVal(
                $catData['track_stock'] ?? $payload['track_stock'] ?? true,
                true
            );
            $name = (string) ($payload['name'] ?? $row['code']);
            $category = (string) ($payload['category'] ?? 'General');
            $code = (string) $row['code'];
            if ($q !== '' &&
                !str_contains(strtolower($name), $q) &&
                !str_contains(strtolower($category), $q) &&
                !str_contains(strtolower($code), $q)
            ) {
                continue;
            }
            $listings[] = [
                'store_id' => $storeId,
                'code' => $code,
                'name' => $name,
                'size' => (string) ($payload['size'] ?? 'Standard'),
                'unit' => (string) ($payload['unit'] ?? 'Pcs'),
                'category' => $category,
                'image_url' => (string) ($payload['image_url'] ?? $payload['imageUrl'] ?? $payload['photo_url'] ?? ''),
                'track_stock' => $trackStock,
                'stock_count' => $trackStock ? (float) $row['stock_count'] : 999.0,
                'price_tzs' => (int) round(((int) $row['price_cents']) / 100),
            ];
        }
        return [
            'data' => [
                'shops' => $shops,
                'listings' => $listings,
                'server_time' => gmdate('c'),
            ],
        ];
    }

    public function listMerchantOrders(string $storeId): array
    {
        $rows = $this->db->rows(
            'SELECT * FROM marketplace_orders WHERE store_id = ? ORDER BY created_at DESC LIMIT 100',
            [$storeId]
        );
        $orders = [];
        foreach ($rows as $row) {
            $items = json_decode((string) ($row['items_json'] ?? '[]'), true);
            if (!is_array($items)) {
                $items = [];
            }
            $orders[] = [
                'id' => (string) $row['id'],
                'store_id' => (string) $row['store_id'],
                'customer_phone' => (string) $row['customer_phone'],
                'customer_name' => (string) $row['customer_name'],
                'fulfilment' => (string) $row['fulfilment'],
                'payment_method' => (string) $row['payment_method'],
                'delivery_address' => (string) ($row['delivery_address'] ?? ''),
                'status' => (string) $row['status'],
                'subtotal_tzs' => (int) round(((int) $row['subtotal_cents']) / 100),
                'delivery_fee_tzs' => (int) round(((int) $row['delivery_fee_cents']) / 100),
                'total_tzs' => (int) round(((int) $row['total_cents']) / 100),
                'items' => $items,
                'akaunting_sync_status' => (string) ($row['akaunting_sync_status'] ?? 'pending'),
                'created_at' => (string) $row['created_at'],
                'updated_at' => (string) $row['updated_at'],
            ];
        }
        return ['data' => ['orders' => $orders, 'server_time' => gmdate('c')]];
    }

    public function createOrder(array $body, string $token = ''): array
    {
        $customer = $this->tryAuthenticateCustomer($token);
        $storeId = trim((string) ($body['store_id'] ?? ''));
        $rawPhone = trim((string) ($body['customer_phone'] ?? ($customer['phone'] ?? '')));
        $customerName = trim((string) ($body['customer_name'] ?? ($customer['name'] ?? 'Customer')));
        if ($customerName === '') {
            $customerName = (string) ($customer['name'] ?? 'Customer');
        }
        $fulfilment = trim((string) ($body['fulfilment'] ?? 'delivery'));
        $paymentMethod = trim((string) ($body['payment_method'] ?? 'M-Pesa'));
        $deliveryAddress = trim((string) ($body['delivery_address'] ?? ''));
        $items = $body['items'] ?? [];

        if ($storeId === '' || $rawPhone === '' || !is_array($items) || $items === []) {
            throw new ApiError(422, 'Provide store_id, customer_phone, and at least one item.');
        }

        try {
            $customerPhone = ApiValidator::formatTanzanianPhone($rawPhone);
        } catch (ApiError) {
            $customerPhone = $rawPhone;
        }

        $storeRows = $this->db->rows('SELECT id, name FROM stores WHERE id = ?', [$storeId]);
        if ($storeRows === []) {
            throw new ApiError(404, 'Participating shop not found.');
        }

        $subtotalTzs = (int) ($body['subtotal_tzs'] ?? 0);
        $deliveryFeeTzs = (int) ($body['delivery_fee_tzs'] ?? 0);
        $totalTzs = (int) ($body['total_tzs'] ?? ($subtotalTzs + $deliveryFeeTzs));
        $orderId = trim((string) ($body['id'] ?? ''));
        if ($orderId === '') {
            $orderId = 'MKT-' . strtoupper(bin2hex(random_bytes(4)));
        }

        $now = gmdate('c');
        $this->db->execute(
            'INSERT INTO marketplace_orders (id, store_id, customer_phone, customer_name, fulfilment, payment_method, delivery_address, status, subtotal_cents, delivery_fee_cents, total_cents, items_json, akaunting_sync_status, created_at, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
                $orderId,
                $storeId,
                $customerPhone,
                $customerName,
                $fulfilment,
                $paymentMethod,
                $deliveryAddress,
                'placed',
                $subtotalTzs * 100,
                $deliveryFeeTzs * 100,
                $totalTzs * 100,
                json_encode($items, JSON_UNESCAPED_UNICODE),
                'pending',
                $now,
                $now,
            ]
        );

        // Push instant alert into the shop's Aza POS notification queue
        try {
            $this->notifications->dispatchPushNotification($storeId, [
                'title' => 'New Marketplace Order ' . $orderId,
                'message' => $customerName . ' (' . $customerPhone . ') · TZS ' . number_format($totalTzs),
                'category' => 'marketplace_order',
                'payload' => ['order_id' => $orderId, 'fulfilment' => $fulfilment],
            ]);
        } catch (Throwable) {
            // Order persists even if push notification table has no device tokens
        }

        return [
            'data' => [
                'id' => $orderId,
                'store_id' => $storeId,
                'status' => 'placed',
                'total_tzs' => $totalTzs,
                'created_at' => $now,
            ],
        ];
    }

    public function updateOrderStatus(string $storeId, string $orderId, array $body): array
    {
        $status = trim((string) ($body['status'] ?? ''));
        $allowed = ['placed', 'confirmed', 'paid', 'fulfilling', 'completed', 'cancelled'];
        if (!in_array($status, $allowed, true)) {
            throw new ApiError(422, 'Invalid order status.');
        }

        $now = gmdate('c');
        $akauntingStatus = $status === 'completed' ? 'queued_for_akaunting' : 'pending';
        $updated = $this->db->execute(
            'UPDATE marketplace_orders SET status = ?, akaunting_sync_status = ?, updated_at = ? WHERE id = ? AND store_id = ?',
            [$status, $akauntingStatus, $now, $orderId, $storeId]
        );
        if ($updated === 0) {
            throw new ApiError(404, 'Marketplace order not found.');
        }

        return [
            'data' => [
                'id' => $orderId,
                'status' => $status,
                'akaunting_sync_status' => $akauntingStatus,
                'updated_at' => $now,
            ],
        ];
    }

    public function listReviews(?string $storeId = null): array
    {
        if ($storeId !== null && trim($storeId) !== '') {
            $rows = $this->db->rows(
                'SELECT * FROM marketplace_reviews WHERE store_id = ? ORDER BY created_at DESC LIMIT 50',
                [trim($storeId)]
            );
        } else {
            $rows = $this->db->rows(
                'SELECT * FROM marketplace_reviews ORDER BY created_at DESC LIMIT 50'
            );
        }
        return ['data' => ['reviews' => $rows]];
    }

    public function createReview(array $body, string $token = ''): array
    {
        $customer = $this->tryAuthenticateCustomer($token);
        $storeId = trim((string) ($body['store_id'] ?? ''));
        $orderId = trim((string) ($body['order_id'] ?? ''));
        $customerName = trim((string) ($body['customer_name'] ?? ($customer['name'] ?? 'Shopper')));
        if ($customerName === '') {
            $customerName = (string) ($customer['name'] ?? 'Shopper');
        }
        $rating = (int) ($body['rating'] ?? 0);
        $comment = trim((string) ($body['comment'] ?? ''));

        if ($storeId === '' || $rating < 1 || $rating > 5) {
            throw new ApiError(422, 'Provide store_id and a rating between 1 and 5.');
        }

        $id = 'REV-' . strtoupper(bin2hex(random_bytes(5)));
        $now = gmdate('c');
        $this->db->execute(
            'INSERT INTO marketplace_reviews (id, store_id, order_id, customer_name, rating, comment, verified_purchase, created_at)
             VALUES (?, ?, ?, ?, ?, ?, 1, ?)',
            [$id, $storeId, $orderId !== '' ? $orderId : null, $customerName, $rating, $comment, $now]
        );

        return [
            'data' => [
                'id' => $id,
                'store_id' => $storeId,
                'rating' => $rating,
                'comment' => $comment,
                'verified_purchase' => true,
                'created_at' => $now,
            ],
        ];
    }

    public function createPriceAlert(array $body, string $token = ''): array
    {
        $customer = $this->tryAuthenticateCustomer($token);
        $phone = trim((string) ($body['customer_phone'] ?? ($customer['phone'] ?? '')));
        $code = trim((string) ($body['product_code'] ?? ''));
        $name = trim((string) ($body['product_name'] ?? ''));
        $targetTzs = (int) ($body['target_price_tzs'] ?? 0);

        if ($phone === '' || $code === '' || $targetTzs <= 0) {
            throw new ApiError(422, 'Provide customer_phone, product_code, and target_price_tzs.');
        }

        $id = 'ALT-' . strtoupper(bin2hex(random_bytes(5)));
        $now = gmdate('c');
        $this->db->execute(
            'INSERT INTO marketplace_price_alerts (id, customer_phone, product_code, product_name, target_price_cents, active, created_at)
             VALUES (?, ?, ?, ?, ?, 1, ?)',
            [$id, $phone, $code, $name !== '' ? $name : $code, $targetTzs * 100, $now]
        );

        return [
            'data' => [
                'id' => $id,
                'product_code' => $code,
                'target_price_tzs' => $targetTzs,
                'active' => true,
                'created_at' => $now,
            ],
        ];
    }

    private function storeProfile(string $storeId): array
    {
        $rows = $this->db->rows(
            "SELECT payload FROM records WHERE store_id = ? AND resource = 'profile' LIMIT 1",
            [$storeId]
        );
        if ($rows === []) {
            return [];
        }
        $decoded = json_decode((string) $rows[0]['payload'], true);
        return is_array($decoded) ? $decoded : [];
    }

    private function storePreferences(string $storeId): array
    {
        $rows = $this->db->rows(
            "SELECT payload FROM records WHERE store_id = ? AND resource = 'preferences' LIMIT 1",
            [$storeId]
        );
        if ($rows === []) {
            return [];
        }
        $decoded = json_decode((string) $rows[0]['payload'], true);
        return is_array($decoded) ? $decoded : [];
    }

    private function boolVal(mixed $raw, bool $fallback): bool
    {
        if ($raw === null) {
            return $fallback;
        }
        if (is_bool($raw)) {
            return $raw;
        }
        if (is_numeric($raw)) {
            return ((int) $raw) !== 0;
        }
        $s = strtolower(trim((string) $raw));
        if (in_array($s, ['true', '1', 'yes'], true)) {
            return true;
        }
        if (in_array($s, ['false', '0', 'no'], true)) {
            return false;
        }
        return $fallback;
    }
}
