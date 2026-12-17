<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

use IsyaratQu\Support\MediaRange;
use IsyaratQu\Support\MediaStreamTicket;

$assert = static function (bool $condition, string $message): void {
    if (!$condition) {
        throw new RuntimeException('FAIL: ' . $message);
    }
    echo "[PASS] $message\n";
};

$range = MediaRange::resolve(100, 'bytes=10-19');
$assert($range !== null && $range['status'] === 206, 'Range request resolves to partial content.');
$assert($range['start'] === 10 && $range['length'] === 10, 'Range response uses the requested byte boundaries.');
$assert($range['content_range'] === 'bytes 10-19/100', 'Range response includes Content-Range metadata.');
$suffix = MediaRange::resolve(100, 'bytes=-12');
$assert($suffix !== null && $suffix['start'] === 88 && $suffix['length'] === 12, 'Suffix byte ranges are supported.');
$assert(MediaRange::resolve(100, 'bytes=100-') === null, 'Unsatisfiable ranges are rejected for HTTP 416 handling.');
$assert(MediaRange::resolve(100, 'items=1-2') === null, 'Malformed ranges are rejected.');

$ticket = new MediaStreamTicket(str_repeat('a', 32));
$issued = $ticket->issue(25, 7, false, 1000);
$verified = $ticket->verify($issued, 1100);
$assert($verified !== null && $verified['id'] === 25 && $verified['user_id'] === 7, 'Valid signed stream tickets retain their media and user scope.');
$changed = $issued;
$changed['id'] = 26;
$assert($ticket->verify($changed, 1100) === null, 'Ticket claims cannot be changed without invalidating the signature.');
$assert($ticket->verify($issued, 3000) === null, 'Expired stream tickets are rejected.');
echo "All media range and ticket tests passed.\n";
