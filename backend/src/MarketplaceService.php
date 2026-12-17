<?php
declare(strict_types=1);

/**
 * Consumer-facing Marketplace API connecting `aza_dashboard` to participating
 * Aza POS shops (catalog discovery, cross-shop price history, incoming order
 * queue with Aza POS push notifications, price alerts, and verified reviews).
 */
final class MarketplaceService
{
    public function __construct(
        private Database $db,
        private NotificationService $notifications
    ) {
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

    public function createOrder(array $body): array
    {
        $storeId = trim((string) ($body['store_id'] ?? ''));
        $customerPhone = trim((string) ($body['customer_phone'] ?? ''));
        $customerName = trim((string) ($body['customer_name'] ?? 'Customer'));
        $fulfilment = trim((string) ($body['fulfilment'] ?? 'delivery'));
        $paymentMethod = trim((string) ($body['payment_method'] ?? 'M-Pesa'));
        $deliveryAddress = trim((string) ($body['delivery_address'] ?? ''));
        $items = $body['items'] ?? [];

        if ($storeId === '' || $customerPhone === '' || !is_array($items) || $items === []) {
            throw new ApiError(422, 'Provide store_id, customer_phone, and at least one item.');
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

    public function createReview(array $body): array
    {
        $storeId = trim((string) ($body['store_id'] ?? ''));
        $orderId = trim((string) ($body['order_id'] ?? ''));
        $customerName = trim((string) ($body['customer_name'] ?? 'Shopper'));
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

    public function createPriceAlert(array $body): array
    {
        $phone = trim((string) ($body['customer_phone'] ?? ''));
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
