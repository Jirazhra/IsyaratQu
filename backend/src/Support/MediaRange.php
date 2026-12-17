<?php

declare(strict_types=1);

namespace IsyaratQu\Support;

final class MediaRange
{
    /** @return array{status:int,start:int,length:int,end:int,content_range:?string}|null */
    public static function resolve(int $fileSize, string $rangeHeader): ?array
    {
        if ($fileSize < 0) {
            return null;
        }

        $start = 0;
        $end = max(0, $fileSize - 1);
        $status = 200;
        $contentRange = null;

        if ($rangeHeader !== '') {
            if (!preg_match('/^bytes=(\d*)-(\d*)$/D', trim($rangeHeader), $matches)
                || ($matches[1] === '' && $matches[2] === '')) {
                return null;
            }

            if ($matches[1] === '') {
                $suffixLength = (int) $matches[2];
                if ($suffixLength <= 0 || $fileSize === 0) {
                    return null;
                }
                $start = max(0, $fileSize - $suffixLength);
            } else {
                $start = (int) $matches[1];
                $end = $matches[2] === '' ? $end : (int) $matches[2];
            }

            if ($start >= $fileSize || $end < $start) {
                return null;
            }

            $end = min($end, $fileSize - 1);
            $status = 206;
            $contentRange = 'bytes ' . $start . '-' . $end . '/' . $fileSize;
        }

        $length = $fileSize === 0 ? 0 : $end - $start + 1;
        return [
            'status' => $status,
            'start' => $start,
            'length' => $length,
            'end' => $end,
            'content_range' => $contentRange,
        ];
    }
}
