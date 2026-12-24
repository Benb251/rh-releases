# RH Proxy (`v2.0.21`)

Công cụ quản lý và kết nối cục bộ cho Codex Desktop/CLI trên Windows 10/11 (không cần quyền Administrator, không cần cài sẵn Node.js, không dùng VBScript).

- **Latest Release:** [`v2.0.21`](https://github.com/Benb251/rh-releases/releases/latest)
- **Checksums:** [`SHA256SUMS.txt`](./SHA256SUMS.txt)
- **Security & Footprint:** [`SECURITY.md`](./SECURITY.md)

## Cài đặt nhanh (1 dòng PowerShell)

Script tự tải gói `.zip` từ GitHub Releases và đối chiếu `SHA-256` trước khi giải nén:
```powershell
irm https://rh.frogh.fun/install.ps1 | iex
```

## Cài đặt thủ công (tự kiểm tra trước khi chạy)

1. Tải `ch-local-setup-v2.0.21.zip` và `SHA256SUMS.txt` tại mục [**Releases**](https://github.com/Benb251/rh-releases/releases/latest).
2. Kiểm tra mã băm `SHA-256`:
   ```powershell
   (Get-FileHash -LiteralPath .\ch-local-setup-v2.0.21.zip -Algorithm SHA256).Hash.ToLowerInvariant()
   ```
   Expected (`v2.0.21`):
   ```text
   6fac3647087e74055917bc22dd91f31e86aa718604527e6e06c564b48ce59d4c
   ```
3. Giải nén gói `.zip` và chạy `install.bat` (có thể xem trước [`scripts/install.ps1`](./scripts/install.ps1)).

## Sử dụng sau khi cài

- Mở `http://127.0.0.1:11504` để nhập License Key và đăng nhập tài khoản ChatGPT (OAuth).
- Kiểm tra trạng thái dịch vụ bằng `%LOCALAPPDATA%\ch-local\status.bat`.

## Footprint & Gỡ cài đặt sạch

- **Thư mục cài đặt:** `%LOCALAPPDATA%\ch-local`
- **Tự khởi động:** `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` (`RHProxy`)
- **Cấu hình Codex:** `~/.codex/config.toml` (có backup `.bak-pre-chlocal-*`) và `~/.codex/AGENTS.md`

Gỡ sạch toàn bộ:
```powershell
irm "https://rh.frogh.fun/setup.ps1?remove=1&lang=en" | iex
```
