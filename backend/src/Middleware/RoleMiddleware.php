<?php

declare(strict_types=1);

namespace IsyaratQu\Middleware;

final class RoleMiddleware
{
    /**
     * Memeriksa apakah pengguna memiliki
     * minimal satu role yang diizinkan.
     *
     * @param array $authenticatedUser Identitas pengguna.
     * @param array $allowedRoles Daftar role yang diizinkan.
     */
    public function allows(
        array $authenticatedUser,
        array $allowedRoles
    ): bool {

        // Mengambil daftar role pengguna.
        $userRoles = $authenticatedUser['roles'] ?? [];

        // Memastikan data role berbentuk array.
        if (
            !is_array($userRoles) ||
            !is_array($allowedRoles) ||
            empty($userRoles) ||
            empty($allowedRoles)
        ) {
            return false;
        }

        // Memastikan seluruh role berupa string.
        $userRoles = array_filter(
            $userRoles,
            static fn ($role): bool =>
                is_string($role) && $role !== ''
        );

        $allowedRoles = array_filter(
            $allowedRoles,
            static fn ($role): bool =>
                is_string($role) && $role !== ''
        );

        // Membandingkan role pengguna dengan
        // role yang diizinkan pada endpoint.
        return !empty(
            array_intersect($userRoles, $allowedRoles)
        );
    }
}