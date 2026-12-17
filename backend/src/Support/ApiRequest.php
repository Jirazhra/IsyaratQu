<?php

declare(strict_types=1);

namespace IsyaratQu\Support;

final class ApiRequest
{
    /** Returns either ['payload' => array] or ['error' => response]. */
    public static function jsonBody(int $maxBytes = 8192): array
    {
        $contentLength = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
        if ($contentLength > $maxBytes) {
            return ['error' => MaterialContentSupport::failure(
                413,
                'Ukuran permintaan terlalu besar.'
            )];
        }

        $contentType = strtolower(trim((string) ($_SERVER['CONTENT_TYPE'] ?? '')));
        if (!str_starts_with($contentType, 'application/json')) {
            return ['error' => MaterialContentSupport::failure(
                415,
                'Gunakan format application/json.'
            )];
        }

        $rawBody = file_get_contents('php://input');
        if (!is_string($rawBody) || strlen($rawBody) > $maxBytes) {
            return ['error' => MaterialContentSupport::failure(
                413,
                'Ukuran permintaan tidak valid.'
            )];
        }

        $payload = json_decode($rawBody, true);
        if (
            !is_array($payload) ||
            array_is_list($payload) ||
            json_last_error() !== JSON_ERROR_NONE
        ) {
            return ['error' => MaterialContentSupport::failure(
                400,
                'Format JSON tidak valid.'
            )];
        }

        return ['payload' => $payload];
    }
}
