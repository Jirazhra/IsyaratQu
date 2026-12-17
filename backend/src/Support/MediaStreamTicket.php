<?php

declare(strict_types=1);

namespace IsyaratQu\Support;

use RuntimeException;

final class MediaStreamTicket
{
    private const TTL_SECONDS = 1800;

    public function __construct(private readonly string $key)
    {
        if (strlen($key) < 32) {
            throw new RuntimeException('Kunci streaming harus memiliki minimal 32 byte.');
        }
    }

    public static function fromPrivateStorage(): self
    {
        $storage = dirname(__DIR__, 2) . DIRECTORY_SEPARATOR . 'storage';
        if (!is_dir($storage) && !mkdir($storage, 0750, true) && !is_dir($storage)) {
            throw new RuntimeException('Penyimpanan tiket media tidak tersedia.');
        }

        $keyPath = $storage . DIRECTORY_SEPARATOR . '.media_stream_signing_key';
        if (!is_file($keyPath)) {
            $handle = @fopen($keyPath, 'x+b');
            if ($handle !== false) {
                $key = random_bytes(32);
                if (fwrite($handle, $key) !== strlen($key)) {
                    fclose($handle);
                    @unlink($keyPath);
                    throw new RuntimeException('Kunci streaming media gagal disimpan.');
                }
                fflush($handle);
                fclose($handle);
                @chmod($keyPath, 0640);
            }
        }

        $key = @file_get_contents($keyPath);
        if (!is_string($key) || strlen($key) < 32) {
            throw new RuntimeException('Kunci streaming media tidak dapat dibaca.');
        }

        return new self($key);
    }

    /** @return array{id:int,user_id:int,admin:int,expires:int,signature:string} */
    public function issue(int $mediaId, int $userId, bool $isAdmin, ?int $now = null): array
    {
        $claims = [
            'id' => $mediaId,
            'user_id' => $userId,
            'admin' => $isAdmin ? 1 : 0,
            'expires' => ($now ?? time()) + self::TTL_SECONDS,
        ];
        $claims['signature'] = $this->signature($claims);
        return $claims;
    }

    /** @return array{id:int,user_id:int,admin:int,expires:int}|null */
    public function verify(array $query, ?int $now = null): ?array
    {
        foreach (['id', 'user_id', 'admin', 'expires'] as $field) {
            if (!isset($query[$field]) || !is_scalar($query[$field])
                || !preg_match('/^[0-9]+$/D', (string) $query[$field])) {
                return null;
            }
        }
        if (!isset($query['signature']) || !is_string($query['signature'])
            || !preg_match('/^[a-f0-9]{64}$/D', $query['signature'])) {
            return null;
        }

        $claims = [
            'id' => (int) $query['id'],
            'user_id' => (int) $query['user_id'],
            'admin' => (int) $query['admin'],
            'expires' => (int) $query['expires'],
        ];
        $currentTime = $now ?? time();
        if ($claims['id'] <= 0 || $claims['user_id'] <= 0
            || !in_array($claims['admin'], [0, 1], true)
            || $claims['expires'] < $currentTime
            || $claims['expires'] > $currentTime + self::TTL_SECONDS) {
            return null;
        }

        return hash_equals($this->signature($claims), $query['signature'])
            ? $claims
            : null;
    }

    private function signature(array $claims): string
    {
        $payload = implode('|', [
            $claims['id'],
            $claims['user_id'],
            $claims['admin'],
            $claims['expires'],
        ]);
        return hash_hmac('sha256', $payload, $this->key);
    }
}
