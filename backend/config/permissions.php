<?php

declare(strict_types=1);

/*
|--------------------------------------------------------------------------
| Konfigurasi Hak Akses IsyaratQu
|--------------------------------------------------------------------------
|
| Setiap endpoint yang membutuhkan autentikasi wajib memiliki
| daftar role yang diperbolehkan mengaksesnya.
|
| admin   : Pengelola aplikasi.
| learner : Pengguna pembelajaran.
|
*/

return [

    // Endpoint autentikasi yang dapat digunakan kedua role.
    'POST /api/auth/logout' => [
        'admin',
        'learner',
    ],

    'GET /api/auth/me' => [
        'admin',
        'learner',
    ],



    // Ringkasan dashboard hanya dapat diakses oleh Admin.
    'GET /api/admin/dashboard' => [
        'admin',
    ],

    // Endpoint pengelolaan pengguna khusus Admin.
    'GET /api/admin/users' => [
        'admin',
    ],


// Category Management.
'GET /api/categories' => [
    'admin',
    'learner',
],

'GET /api/admin/categories' => [
    'admin',
],

'POST /api/admin/categories' => [
    'admin',
],

'PUT /api/admin/categories' => [
    'admin',
],


    // Learner and Admin may view published learning materials.
    'GET /api/materials' => ['admin', 'learner'],
    'GET /api/material-media' => ['admin', 'learner'],
    'GET /api/material-media/file' => ['admin', 'learner'],
    'HEAD /api/material-media/file' => ['admin', 'learner'],
    'POST /api/material-media/stream-ticket' => ['admin', 'learner'],
    'GET /api/material-references' => ['admin', 'learner'],

    // Content management is restricted to Admin.
    'GET /api/admin/materials' => ['admin'],
    'POST /api/admin/materials' => ['admin'],
    'PUT /api/admin/materials' => ['admin'],
    'POST /api/admin/materials/finalize' => ['admin'],
    'PUT /api/admin/materials/availability' => ['admin'],
    'GET /api/admin/material-media' => ['admin'],
    'POST /api/admin/material-media' => ['admin'],
    'PUT /api/admin/material-media' => ['admin'],
    'GET /api/admin/material-references' => ['admin'],
    'POST /api/admin/material-references' => ['admin'],
    'PUT /api/admin/material-references' => ['admin'],



    // Learning progress and practice are private to the Learner account.
    'GET /api/learning/progress' => ['learner'],
    'GET /api/learning/material-progress' => ['learner'],
    'POST /api/learning/material-progress/open' => ['learner'],
    'POST /api/learning/material-progress/complete' => ['learner'],
    'GET /api/practice-sessions' => ['learner'],
    'POST /api/practice-sessions' => ['learner'],
    'POST /api/practice-sessions/end' => ['learner'],

    // Admin progress report.
    'GET /api/admin/learning/progress' => ['admin'],

    // Published quizzes are available to Learner; quiz authoring is Admin-only.
    'GET /api/quizzes' => ['learner'],
    'GET /api/admin/quizzes' => ['admin'],
    'POST /api/admin/quizzes' => ['admin'],
    'PUT /api/admin/quizzes' => ['admin'],
    'POST /api/admin/quiz-versions' => ['admin'],
    'POST /api/admin/quiz-versions/finalize' => ['admin'],
    'POST /api/admin/questions' => ['admin'],
    'PUT /api/admin/questions' => ['admin'],
    'DELETE /api/admin/questions' => ['admin'],

    // Learner can access only their own attempts (enforced in service queries).
    'GET /api/quiz-attempts' => ['learner'],
    'POST /api/quiz-attempts' => ['learner'],
    'POST /api/quiz-attempts/answer' => ['learner'],
    'POST /api/quiz-attempts/submit' => ['learner'],
    'POST /api/quiz-attempts/abandon' => ['learner'],

];
