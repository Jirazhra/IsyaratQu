$ErrorActionPreference = 'Stop'

$baseUrl = 'http://127.0.0.1:8000'
$mysql = 'D:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe'
$timestamp = Get-Date -Format 'yyyyMMddHHmmss'
$testUsername = "media_test_$timestamp"
$testPassword = 'Media-Test-IsyaratQu-2026!'
$categoryId = 0
$materialId = 0
$learnerToken = $null
$httpClient = $null

function Invoke-Api {
    param(
        [string]$Method,
        [string]$Path,
        $Body = $null,
        [string]$Token = $null
    )

    $parameters = @{
        Uri = "$baseUrl$Path"
        Method = $Method
    }
    if ($null -ne $Body) {
        $parameters.ContentType = 'application/json'
        $parameters.Body = ConvertTo-Json -InputObject $Body -Depth 10
    }
    if ($Token) {
        $parameters.Headers = @{ Authorization = "Bearer $Token" }
    }
    Invoke-RestMethod @parameters
}

function Send-Media {
    param(
        [string]$Path,
        [string]$FilePath,
        [string]$MimeType,
        [string]$Token
    )

    $form = [System.Net.Http.MultipartFormDataContent]::new()
    $form.Add([System.Net.Http.StringContent]::new([string]$materialId), 'material_id')
    $form.Add([System.Net.Http.StringContent]::new('Media uji IsyaratQu'), 'caption')
    $form.Add([System.Net.Http.StringContent]::new('File uji sementara'), 'alt_text')
    $form.Add([System.Net.Http.StringContent]::new('1'), 'display_order')

    $bytes = [System.IO.File]::ReadAllBytes($FilePath)
    $content = [System.Net.Http.ByteArrayContent]::new($bytes)
    $content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse($MimeType)
    $form.Add($content, 'media_file', [System.IO.Path]::GetFileName($FilePath))

    $request = [System.Net.Http.HttpRequestMessage]::new(
        [System.Net.Http.HttpMethod]::Post,
        "$baseUrl$Path"
    )
    $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token)
    $request.Content = $form

    $response = $httpClient.SendAsync($request).GetAwaiter().GetResult()
    $responseBody = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()

    if (-not $response.IsSuccessStatusCode) {
        throw "Upload $MimeType gagal. HTTP $([int]$response.StatusCode): $responseBody"
    }

    $responseBody | ConvertFrom-Json
}

try {
    Add-Type -AssemblyName System.Net.Http
    $httpClient = [System.Net.Http.HttpClient]::new()
    $httpClient.Timeout = [TimeSpan]::FromMinutes(3)

    Write-Host "`n=== MEDIA UPLOAD API TEST ===" -ForegroundColor Cyan

    # Login Admin.
    $adminLogin = Invoke-Api POST '/api/auth/login' @{
        username = 'admin'
        password = 'admin123'
    }
    $adminToken = $adminLogin.data.access_token
    if (-not $adminToken) { throw 'Token Admin tidak ditemukan.' }
    Write-Host '[PASS] Login Admin' -ForegroundColor Green

    # Buat kategori sementara.
    $category = Invoke-Api POST '/api/admin/categories' @{
        name = "Kategori Media $timestamp"
        slug = "kategori-media-$timestamp"
        description = 'Kategori sementara pengujian upload.'
        parent_id = $null
        display_order = 999
    } $adminToken
    $categoryId = [int]$category.data.category.id
    Write-Host '[PASS] Kategori uji dibuat' -ForegroundColor Green

    # Buat materi sementara.
    $material = Invoke-Api POST '/api/admin/materials' @{
        category_id = $categoryId
        title = "Materi Media $timestamp"
        arabic_text = 'ا'
        description = 'Materi sementara untuk menguji upload media.'
        instruction = 'Perhatikan demonstrasi posisi tangan.'
        display_order = 1
    } $adminToken
    $materialId = [int]$material.data.material.id
    Write-Host '[PASS] Materi uji dibuat' -ForegroundColor Green

    # Upload satu gambar dan satu video MP4 langsung ke backend.
    $imagePath = Join-Path $PSScriptRoot 'fixtures\sample-image.png'
    $videoPath = Join-Path $PSScriptRoot 'fixtures\sample-video.mp4'

    $imageResult = Send-Media '/api/admin/material-media' $imagePath 'image/png' $adminToken
    $imageId = [int]$imageResult.data.media.id
    Write-Host '[PASS] Upload gambar PNG' -ForegroundColor Green

    $videoResult = Send-Media '/api/admin/material-media' $videoPath 'video/mp4' $adminToken
    $videoId = [int]$videoResult.data.media.id
    Write-Host '[PASS] Upload video MP4' -ForegroundColor Green

    # Tambahkan referensi halaman agar materi memenuhi syarat publikasi.
    $null = Invoke-Api POST '/api/admin/material-references' @{
        material_id = $materialId
        source_title = 'Referensi Uji Media IsyaratQu'
        institution = 'Tim Pengembang'
        publication_year = 2026
        page_number = '1'
        notes = 'Referensi sementara untuk pengujian.'
    } $adminToken
    Write-Host '[PASS] Referensi materi ditambahkan' -ForegroundColor Green

    # Buat akun Learner sementara.
    $null = Invoke-Api POST '/api/auth/register' @{
        username = $testUsername
        password = $testPassword
        display_name = 'Learner Media Test'
    }
    $learnerLogin = Invoke-Api POST '/api/auth/login' @{
        username = $testUsername
        password = $testPassword
    }
    $learnerToken = $learnerLogin.data.access_token
    if (-not $learnerToken) { throw 'Token Learner tidak ditemukan.' }
    Write-Host '[PASS] Registrasi dan login Learner' -ForegroundColor Green

    # Finalisasi menjalankan validasi sebelum materi tersedia bagi Learner.
    $finalized = Invoke-Api POST '/api/admin/materials/finalize' @{ material_id = $materialId } $adminToken
    if ($finalized.data.publication_status -ne 'published') {
        throw 'Finalisasi tidak mengonfirmasi status available.'
    }
    Write-Host '[PASS] Materi uji berhasil difinalisasi dan tersedia' -ForegroundColor Green

    # Learner mengakses video dengan byte range untuk menguji dukungan seek.
    $videoRequest = [System.Net.Http.HttpRequestMessage]::new(
        [System.Net.Http.HttpMethod]::Get,
        "$baseUrl/api/material-media/file?id=$videoId"
    )
    $videoRequest.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $learnerToken)
    $videoRequest.Headers.Range = [System.Net.Http.Headers.RangeHeaderValue]::new(0, 10)
    $videoResponse = $httpClient.SendAsync($videoRequest).GetAwaiter().GetResult()

    if ([int]$videoResponse.StatusCode -ne 206) {
        $body = $videoResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        throw "Video range streaming tidak menghasilkan HTTP 206. HTTP $([int]$videoResponse.StatusCode): $body"
    }
    if ($videoResponse.Content.Headers.ContentType.MediaType -ne 'video/mp4') {
        throw 'Content-Type video bukan video/mp4.'
    }
    Write-Host '[PASS] Learner dapat streaming video MP4 dengan HTTP Range 206' -ForegroundColor Green

    Write-Host "`nSEMUA PENGUJIAN UPLOAD MEDIA BERHASIL!" -ForegroundColor Green
}
finally {
    if ($httpClient) { $httpClient.Dispose() }

    # Cleanup hanya untuk kategori, materi, media, referensi, log,
    # dan akun Learner yang dibuat khusus oleh script ini.
    if (Test-Path $mysql) {
        $filePaths = @()
        if ($materialId -gt 0) {
            $selectFiles = "USE isyaratqu; SELECT file_path FROM material_media WHERE material_id = $materialId;"
            $filePaths = @(& $mysql -N -B -u root -h 127.0.0.1 -P 3306 -e $selectFiles)
        }

        $sql = 'USE isyaratqu;'
        if ($materialId -gt 0) {
            $sql += " DELETE FROM admin_activity_logs WHERE target_type='material' AND target_id=$materialId;"
            $sql += " DELETE FROM material_references WHERE material_id=$materialId;"
            $sql += " DELETE FROM material_media WHERE material_id=$materialId;"
            $sql += " DELETE FROM materials WHERE id=$materialId;"
        }
        if ($categoryId -gt 0) {
            $sql += " DELETE FROM admin_activity_logs WHERE target_type='category' AND target_id=$categoryId;"
            $sql += " DELETE FROM categories WHERE id=$categoryId;"
        }
        $sql += " DELETE FROM users WHERE username='$testUsername';"

        & $mysql -u root -h 127.0.0.1 -P 3306 -e $sql
        if ($LASTEXITCODE -eq 0) {
            foreach ($relative in $filePaths) {
                if ($relative) {
                    $absolute = Join-Path (Split-Path $PSScriptRoot -Parent) ('storage\' + ($relative -replace '/', '\'))
                    if (Test-Path $absolute) { Remove-Item $absolute -Force }
                }
            }
            if ($materialId -gt 0) {
                $mediaDirectory = Join-Path (Split-Path $PSScriptRoot -Parent) "storage\materials\$materialId"
                if (Test-Path $mediaDirectory) { Remove-Item $mediaDirectory -Force -ErrorAction SilentlyContinue }
            }
            Write-Host '[CLEANUP] Data dan file sementara berhasil dibersihkan.' -ForegroundColor Green
        }
        else {
            Write-Warning 'Cleanup database gagal. Periksa akun dan data uji secara manual.'
        }
    }
}
