<?php

declare(strict_types=1);

/*
|--------------------------------------------------------------------------
| API Routes
|--------------------------------------------------------------------------
| Daftar endpoint backend IsyaratQu.
*/

return [

    // Memeriksa kondisi API dan database.
    'GET /api/health' => static function (PDO $pdo, ?array $authenticatedUser = null): array {

        $statement = $pdo->query(
            'SELECT DATABASE() AS database_name, VERSION() AS mysql_version'
        );

        $database = $statement->fetch();

        return [
            'success' => true,
            'message' => 'API IsyaratQu berjalan dengan baik.',
            'data' => [
                'application' => 'IsyaratQu',
                'api_status' => 'online',
                'database_status' => 'connected',
                'database_name' => $database['database_name'],
                'mysql_version' => $database['mysql_version'],
            ],
        ];
    },


    // Mengambil ringkasan data untuk Dashboard Admin.
    'GET /api/admin/dashboard' => static function (
        PDO $pdo,
        ?array $authenticatedUser = null
    ): array {
        $service = new \IsyaratQu\Services\AdminDashboardService($pdo);

        return $service->getDashboard();
    },

    // Memproses registrasi akun Learner.
    'POST /api/auth/register' => static function (
        PDO $pdo,
        ?array $authenticatedUser = null
    ): array {

        // Membatasi ukuran permintaan.
        if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
            return [
                '_http_status' => 413,
                'success' => false,
                'message' => 'Ukuran permintaan terlalu besar.',
            ];
        }

        // Memastikan format permintaan JSON.
        $contentType = strtolower(
            trim((string) ($_SERVER['CONTENT_TYPE'] ?? ''))
        );

        if (!str_starts_with($contentType, 'application/json')) {
            return [
                '_http_status' => 415,
                'success' => false,
                'message' => 'Gunakan format application/json.',
            ];
        }

        // Membaca isi permintaan.
        $rawBody = file_get_contents('php://input');

        if (!is_string($rawBody) || strlen($rawBody) > 8192) {
            return [
                '_http_status' => 413,
                'success' => false,
                'message' => 'Ukuran permintaan tidak valid.',
            ];
        }

        // Mengubah JSON menjadi array PHP.
        $payload = json_decode($rawBody, true);

        if (
            !is_array($payload) ||
            array_is_list($payload) ||
            json_last_error() !== JSON_ERROR_NONE
        ) {
            return [
                '_http_status' => 400,
                'success' => false,
                'message' => 'Format JSON tidak valid.',
            ];
        }

        // Menjalankan proses registrasi.
        $registrationService =
            new \IsyaratQu\Services\RegistrationService($pdo);

        return $registrationService->register($payload);
    },

    // Memproses login pengguna.
    'POST /api/auth/login' => static function (PDO $pdo, ?array $authenticatedUser = null): array {

        // Membatasi ukuran permintaan login.
        if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
            return [
                '_http_status' => 413,
                'success' => false,
                'message' => 'Ukuran permintaan terlalu besar.',
            ];
        }

        // Memastikan frontend mengirim JSON.
        $contentType = strtolower(
            trim((string) ($_SERVER['CONTENT_TYPE'] ?? ''))
        );

        if (!str_starts_with($contentType, 'application/json')) {
            return [
                '_http_status' => 415,
                'success' => false,
                'message' => 'Gunakan format application/json.',
            ];
        }

        // Membaca isi permintaan.
        $rawBody = file_get_contents('php://input');

        if (!is_string($rawBody) || strlen($rawBody) > 8192) {
            return [
                '_http_status' => 413,
                'success' => false,
                'message' => 'Ukuran permintaan tidak valid.',
            ];
        }

        // Mengubah JSON menjadi array PHP.
        $payload = json_decode($rawBody, true);

        if (
            !is_array($payload) ||
            array_is_list($payload) ||
            json_last_error() !== JSON_ERROR_NONE
        ) {
            return [
                '_http_status' => 400,
                'success' => false,
                'message' => 'Format JSON tidak valid.',
            ];
        }

        // Mengambil username dan password.
        $username = $payload['username'] ?? null;
        $password = $payload['password'] ?? null;

        if (
            !is_string($username) ||
            !is_string($password)
        ) {
            return [
                '_http_status' => 422,
                'success' => false,
                'message' => 'Username dan password wajib diisi.',
            ];
        }

        $username = trim($username);

        if (
            !preg_match('/^.{1,50}$/us', $username) ||
            strlen($password) < 1 ||
            strlen($password) > 4096
        ) {
            return [
                '_http_status' => 422,
                'success' => false,
                'message' => 'Username atau password tidak valid.',
            ];
        }

        // Mencari akun berdasarkan username.
        $statement = $pdo->prepare(
            'SELECT
                id,
                username,
                password_hash,
                display_name,
                avatar_path,
                account_status
             FROM users
             WHERE username = :username
             LIMIT 1'
        );

        $statement->execute([
            'username' => $username,
        ]);

        $user = $statement->fetch();

        // Hash dummy membantu menjaga konsistensi verifikasi
        // ketika username tidak ditemukan.
        $dummyHash =
            '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.';

        $storedHash = is_array($user)
            ? (string) $user['password_hash']
            : $dummyHash;

        // Memverifikasi password.
        $passwordValid = password_verify(
            $password,
            $storedHash
        );

        // Tidak membocorkan apakah username terdaftar.
        if (
            !$user ||
            !$passwordValid ||
            $user['account_status'] !== 'active'
        ) {
            return [
                '_http_status' => 401,
                'success' => false,
                'message' => 'Username atau password salah.',
            ];
        }

        // Memperbarui hash apabila algoritma password berubah.
        if (password_needs_rehash(
            $storedHash,
            PASSWORD_DEFAULT
        )) {
            $newHash = password_hash(
                $password,
                PASSWORD_DEFAULT
            );

            $updatePassword = $pdo->prepare(
                'UPDATE users
                 SET password_hash = :password_hash
                 WHERE id = :user_id'
            );

            $updatePassword->execute([
                'password_hash' => $newHash,
                'user_id' => $user['id'],
            ]);
        }

        // Mengambil role pengguna.
        $roleQuery = $pdo->prepare(
            'SELECT r.name
             FROM user_roles ur
             INNER JOIN roles r ON r.id = ur.role_id
             WHERE ur.user_id = :user_id
             ORDER BY r.name ASC'
        );

        $roleQuery->execute([
            'user_id' => $user['id'],
        ]);

        $roles = $roleQuery->fetchAll(PDO::FETCH_COLUMN);

        if (empty($roles)) {
            return [
                '_http_status' => 403,
                'success' => false,
                'message' => 'Akun belum memiliki hak akses.',
            ];
        }

        // Membuat token melalui Authentication Service.
        $authConfig = require dirname(__DIR__) . '/config/auth.php';

        $authService = new \IsyaratQu\Services\AuthService(
            $pdo,
            $authConfig
        );

        $token = $authService->issueToken(
            (int) $user['id'],
            $_SERVER['REMOTE_ADDR'] ?? null,
            $_SERVER['HTTP_USER_AGENT'] ?? null
        );

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Login berhasil.',
            'data' => [
                'access_token' => $token['access_token'],
                'token_type' => $token['token_type'],
                'expires_at' => $token['expires_at'],
                'user' => [
                    'id' => (int) $user['id'],
                    'username' => $user['username'],
                    'display_name' => $user['display_name'],
                    'avatar_path' => $user['avatar_path'],
                    'roles' => $roles,
                ],
            ],
        ];
    },


    // Memproses logout dan mencabut token pengguna.
    'POST /api/auth/logout' => static function (PDO $pdo, ?array $authenticatedUser = null): array {

        // Mengambil Authorization header.
        $authorization = $_SERVER['HTTP_AUTHORIZATION']
            ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
            ?? '';

        // Alternatif membaca header.
        if (
            $authorization === '' &&
            function_exists('getallheaders')
        ) {
            foreach (getallheaders() as $name => $value) {
                if (strtolower($name) === 'authorization') {
                    $authorization = $value;
                    break;
                }
            }
        }

        // Memvalidasi format Bearer Token.
        if (
            !preg_match(
                '/^Bearer\s+([a-f0-9]{64})$/iD',
                trim($authorization),
                $matches
            )
        ) {
            return [
                '_http_status' => 401,
                'success' => false,
                'message' => 'Token tidak valid atau tidak tersedia.',
            ];
        }

        // Memuat konfigurasi autentikasi.
        $authConfig = require dirname(__DIR__) . '/config/auth.php';

        $authService = new \IsyaratQu\Services\AuthService(
            $pdo,
            $authConfig
        );

        // Mencabut token.
        $revoked = $authService->revokeToken($matches[1]);

        if (!$revoked) {
            return [
                '_http_status' => 401,
                'success' => false,
                'message' => 'Token tidak valid atau sudah dicabut.',
            ];
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Logout berhasil.',
        ];
    },

    // Mengambil informasi pengguna yang sedang login.
    'GET /api/auth/me' => static function (
        PDO $pdo,
        ?array $authenticatedUser = null
    ): array {

        // Memastikan pengguna sudah terautentikasi.
        if ($authenticatedUser === null) {
            return [
                '_http_status' => 401,
                'success' => false,
                'message' => 'Autentikasi diperlukan.',
            ];
        }

        // Mengembalikan informasi pengguna.
        return [
            'success' => true,
            'message' => 'Data pengguna berhasil diambil.',
            'data' => [
                'user' => [
                    'id' => (int) $authenticatedUser['id'],
                    'username' => $authenticatedUser['username'],
                    'display_name' => $authenticatedUser['display_name'],
                    'avatar_path' => $authenticatedUser['avatar_path'],
                    'roles' => $authenticatedUser['roles'],
                ],
            ],
        ];
    },



    // Mengambil daftar pengguna khusus Admin.
    'GET /api/admin/users' => static function (
        PDO $pdo,
        ?array $authenticatedUser = null
    ): array {

        // Memastikan pengguna sudah terautentikasi.
        if ($authenticatedUser === null) {
            return [
                '_http_status' => 401,
                'success' => false,
                'message' => 'Autentikasi diperlukan.',
            ];
        }

        // Mengambil data seluruh pengguna.
        $userService =
            new \IsyaratQu\Services\UserManagementService($pdo);

        return $userService->getAllUsers();
    },


// =====================================
// CATEGORY MANAGEMENT API
// =====================================

// Mengambil kategori pembelajaran.
'GET /api/categories' => static function (
    PDO $pdo,
    ?array $authenticatedUser = null
): array {
    $service = new \IsyaratQu\Services\CategoryService($pdo);

    return $service->getLearningCategories();
},

// Mengambil seluruh kategori untuk Admin.
'GET /api/admin/categories' => static function (
    PDO $pdo,
    ?array $authenticatedUser = null
): array {
    $service = new \IsyaratQu\Services\CategoryService($pdo);

    return $service->getAdminCategories();
},

// Membuat kategori baru.
'POST /api/admin/categories' => static function (
    PDO $pdo,
    ?array $authenticatedUser = null
): array {

    // Membatasi ukuran permintaan.
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
        return [
            '_http_status' => 413,
            'success' => false,
            'message' => 'Ukuran permintaan terlalu besar.',
        ];
    }

    // Memastikan format JSON.
    $contentType = strtolower(
        trim((string) ($_SERVER['CONTENT_TYPE'] ?? ''))
    );

    if (!str_starts_with($contentType, 'application/json')) {
        return [
            '_http_status' => 415,
            'success' => false,
            'message' => 'Gunakan format application/json.',
        ];
    }

    // Membaca dan memvalidasi JSON.
    $rawBody = file_get_contents('php://input');

    if (!is_string($rawBody) || strlen($rawBody) > 8192) {
        return [
            '_http_status' => 413,
            'success' => false,
            'message' => 'Ukuran permintaan tidak valid.',
        ];
    }

    $payload = json_decode($rawBody, true);

    if (
        !is_array($payload) ||
        array_is_list($payload) ||
        json_last_error() !== JSON_ERROR_NONE
    ) {
        return [
            '_http_status' => 400,
            'success' => false,
            'message' => 'Format JSON tidak valid.',
        ];
    }

    if (
        $authenticatedUser === null ||
        !isset($authenticatedUser['id'])
    ) {
        return [
            '_http_status' => 401,
            'success' => false,
            'message' => 'Autentikasi diperlukan.',
        ];
    }

    $service = new \IsyaratQu\Services\CategoryService($pdo);

    return $service->createCategory(
        $payload,
        (int) $authenticatedUser['id']
    );
},

// Memperbarui kategori.
'PUT /api/admin/categories' => static function (
    PDO $pdo,
    ?array $authenticatedUser = null
): array {

    // Membatasi ukuran permintaan.
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
        return [
            '_http_status' => 413,
            'success' => false,
            'message' => 'Ukuran permintaan terlalu besar.',
        ];
    }

    // Memastikan format JSON.
    $contentType = strtolower(
        trim((string) ($_SERVER['CONTENT_TYPE'] ?? ''))
    );

    if (!str_starts_with($contentType, 'application/json')) {
        return [
            '_http_status' => 415,
            'success' => false,
            'message' => 'Gunakan format application/json.',
        ];
    }

    // Membaca dan memvalidasi JSON.
    $rawBody = file_get_contents('php://input');

    if (!is_string($rawBody) || strlen($rawBody) > 8192) {
        return [
            '_http_status' => 413,
            'success' => false,
            'message' => 'Ukuran permintaan tidak valid.',
        ];
    }

    $payload = json_decode($rawBody, true);

    if (
        !is_array($payload) ||
        array_is_list($payload) ||
        json_last_error() !== JSON_ERROR_NONE
    ) {
        return [
            '_http_status' => 400,
            'success' => false,
            'message' => 'Format JSON tidak valid.',
        ];
    }

    if (
        $authenticatedUser === null ||
        !isset($authenticatedUser['id'])
    ) {
        return [
            '_http_status' => 401,
            'success' => false,
            'message' => 'Autentikasi diperlukan.',
        ];
    }

    $service = new \IsyaratQu\Services\CategoryService($pdo);

    return $service->updateCategory(
        $payload,
        (int) $authenticatedUser['id']
    );
},


// =====================================
// MATERIAL MANAGEMENT API
// =====================================

'GET /api/materials' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\MaterialService($pdo);
    if (array_key_exists('id', $_GET)) {
        return $service->getLearningMaterialDetail($_GET['id']);
    }
    return $service->getLearningMaterials($_GET['category_id'] ?? null);
},

'GET /api/admin/materials' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\MaterialService($pdo);
    if (array_key_exists('id', $_GET)) {
        return $service->getAdminMaterialDetail($_GET['id']);
    }
    return $service->getAdminMaterials(
        $_GET['category_id'] ?? null,
        $_GET['publication_status'] ?? null
    );
},

'POST /api/admin/materials' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\MaterialService($pdo);
    return $service->createMaterial($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'PUT /api/admin/materials' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\MaterialService($pdo);
    return $service->updateMaterial($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

// =====================================
// MATERIAL MEDIA API
// =====================================

'GET /api/material-media' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\MediaService($pdo);
    return $service->getLearnerMedia($_GET['material_id'] ?? null);
},

'GET /api/admin/material-media' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\MediaService($pdo);
    return $service->getAdminMedia($_GET['material_id'] ?? null);
},

'POST /api/admin/material-media' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    // 60 MB memberi ruang untuk multipart boundary di atas batas file video 50 MB.
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 60 * 1024 * 1024) {
        return \IsyaratQu\Support\MaterialContentSupport::failure(413, 'Ukuran permintaan upload melebihi 60 MB.');
    }
    if (empty($_FILES) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
        return \IsyaratQu\Support\MaterialContentSupport::failure(413, 'Upload melebihi batas konfigurasi PHP atau tidak dapat diproses.');
    }
    $service = new \IsyaratQu\Services\MediaService($pdo);
    return $service->uploadMedia(
        $_POST,
        $_FILES['media_file'] ?? [],
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

'PUT /api/admin/material-media' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\MediaService($pdo);
    return $service->updateMedia($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

// File disimpan di luar public dan hanya dialirkan setelah autentikasi.
'GET /api/material-media/file' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $roles = $authenticatedUser['roles'] ?? [];
    $isAdmin = is_array($roles) && in_array('admin', $roles, true);
    $service = new \IsyaratQu\Services\MediaService($pdo);
    return $service->getFileForStreaming(
        $_GET['id'] ?? null,
        $isAdmin,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

'HEAD /api/material-media/file' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $roles = $authenticatedUser['roles'] ?? [];
    $isAdmin = is_array($roles) && in_array('admin', $roles, true);
    return (new \IsyaratQu\Services\MediaService($pdo))->getFileForStreaming(
        $_GET['id'] ?? null,
        $isAdmin,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

'POST /api/material-media/stream-ticket' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) return $body['error'];

    $userId = (int) ($authenticatedUser['id'] ?? 0);
    $roles = $authenticatedUser['roles'] ?? [];
    $isAdmin = is_array($roles) && in_array('admin', $roles, true);
    $mediaId = \IsyaratQu\Support\MaterialContentSupport::validPositiveId(
        $body['payload']['media_id'] ?? null
    );
    if ($mediaId === null) {
        return \IsyaratQu\Support\MaterialContentSupport::failure(422, 'ID media tidak valid.');
    }

    $file = (new \IsyaratQu\Services\MediaService($pdo))->getFileForStreaming(
        $mediaId,
        $isAdmin,
        $userId
    );
    if (!isset($file['_file_response'])) return $file;

    $ticket = \IsyaratQu\Support\MediaStreamTicket::fromPrivateStorage()
        ->issue($mediaId, $userId, $isAdmin);
    $path = '/api/material-media/stream?' . http_build_query($ticket, '', '&', PHP_QUERY_RFC3986);
    return [
        '_http_status' => 201,
        'success' => true,
        'message' => 'Akses streaming sementara diterbitkan.',
        'data' => ['file_path' => $path, 'expires_at' => $ticket['expires']],
    ];
},

'GET /api/material-media/stream' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $claims = \IsyaratQu\Support\MediaStreamTicket::fromPrivateStorage()->verify($_GET);
    if ($claims === null) {
        return \IsyaratQu\Support\MaterialContentSupport::failure(401, 'Akses streaming tidak valid atau telah kedaluwarsa.');
    }
    return (new \IsyaratQu\Services\MediaService($pdo))->getFileForSignedStreaming($claims);
},

'HEAD /api/material-media/stream' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $claims = \IsyaratQu\Support\MediaStreamTicket::fromPrivateStorage()->verify($_GET);
    if ($claims === null) {
        return \IsyaratQu\Support\MaterialContentSupport::failure(401, 'Akses streaming tidak valid atau telah kedaluwarsa.');
    }
    return (new \IsyaratQu\Services\MediaService($pdo))->getFileForSignedStreaming($claims);
},

// =====================================
// MATERIAL REFERENCE API
// =====================================

'GET /api/material-references' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\ReferenceService($pdo);
    return $service->getLearnerReferences($_GET['material_id'] ?? null);
},

'GET /api/admin/material-references' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\ReferenceService($pdo);
    return $service->getAdminReferences($_GET['material_id'] ?? null);
},

'POST /api/admin/material-references' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\ReferenceService($pdo);
    return $service->createReference($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'PUT /api/admin/material-references' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\ReferenceService($pdo);
    return $service->updateReference($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

// =====================================
// MATERIAL FINALIZATION AND AVAILABILITY API

'POST /api/admin/materials/finalize' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) return $body['error'];
    return (new \IsyaratQu\Services\MaterialService($pdo))->finalizeMaterial(
        $body['payload']['material_id'] ?? null,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

'PUT /api/admin/materials/availability' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) return $body['error'];
    return (new \IsyaratQu\Services\MaterialService($pdo))->setAvailability(
        $body['payload']['material_id'] ?? null,
        $body['payload']['available'] ?? null,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},
// =====================================



// =====================================
// LEARNING PROGRESS AND PRACTICE API
// =====================================

'GET /api/learning/progress' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->getProgress((int) ($authenticatedUser['id'] ?? 0));
},

'GET /api/learning/material-progress' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->getMaterialProgress(
        (int) ($authenticatedUser['id'] ?? 0),
        $_GET['material_id'] ?? null
    );
},

'POST /api/learning/material-progress/open' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->openMaterial(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['material_id'] ?? null
    );
},

'POST /api/learning/material-progress/complete' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->completeMaterial(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['material_id'] ?? null
    );
},

'GET /api/practice-sessions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->getPracticeSessions(
        (int) ($authenticatedUser['id'] ?? 0),
        $_GET['material_id'] ?? null
    );
},

'POST /api/practice-sessions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->startPracticeSession(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']
    );
},

'POST /api/practice-sessions/end' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->endPracticeSession(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['session_id'] ?? null
    );
},

'GET /api/admin/learning/progress' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\LearningService($pdo);
    return $service->getAdminUserProgress($_GET['user_id'] ?? null);
},

// =====================================
// QUIZ MANAGEMENT API
// =====================================

'GET /api/quizzes' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    if (array_key_exists('id', $_GET)) {
        return $service->getLearnerQuizDetail($_GET['id']);
    }
    return $service->getLearnerQuizzes($_GET['category_id'] ?? null);
},

'GET /api/admin/quizzes' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    if (array_key_exists('id', $_GET)) {
        return $service->getAdminQuizDetail($_GET['id']);
    }
    return $service->getAdminQuizzes();
},

'POST /api/admin/quizzes' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->createQuiz($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'PUT /api/admin/quizzes' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->updateQuiz($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'POST /api/admin/quiz-versions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->createVersion($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'POST /api/admin/quiz-versions/finalize' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->finalizeVersion(
        $body['payload']['quiz_version_id'] ?? null,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

'POST /api/admin/questions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->createQuestion($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'PUT /api/admin/questions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->updateQuestion($body['payload'], (int) ($authenticatedUser['id'] ?? 0));
},

'DELETE /api/admin/questions' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizManagementService($pdo);
    return $service->deleteQuestion(
        $body['payload']['question_id'] ?? null,
        (int) ($authenticatedUser['id'] ?? 0)
    );
},

// =====================================
// QUIZ ATTEMPT API
// =====================================

'GET /api/quiz-attempts' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $service = new \IsyaratQu\Services\QuizAttemptService($pdo);
    $userId = (int) ($authenticatedUser['id'] ?? 0);
    if (array_key_exists('id', $_GET)) {
        return $service->getAttemptDetail($userId, $_GET['id']);
    }
    return $service->getAttemptHistory($userId);
},

'POST /api/quiz-attempts' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizAttemptService($pdo);
    return $service->startAttempt(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['quiz_id'] ?? null
    );
},

'POST /api/quiz-attempts/answer' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizAttemptService($pdo);
    return $service->saveAnswer(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']
    );
},

'POST /api/quiz-attempts/submit' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizAttemptService($pdo);
    return $service->submitAttempt(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['attempt_id'] ?? null
    );
},

'POST /api/quiz-attempts/abandon' => static function (PDO $pdo, ?array $authenticatedUser = null): array {
    $body = \IsyaratQu\Support\ApiRequest::jsonBody();
    if (isset($body['error'])) {
        return $body['error'];
    }
    $service = new \IsyaratQu\Services\QuizAttemptService($pdo);
    return $service->abandonAttempt(
        (int) ($authenticatedUser['id'] ?? 0),
        $body['payload']['attempt_id'] ?? null
    );
},

];
