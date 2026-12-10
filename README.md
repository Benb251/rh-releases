# ch-local (RH Proxy `v2.0.7`)

Local proxy & runtime manager cho Codex trên Windows 10/11 (không cần quyền Administrator, không cần cài sẵn Node.js, không dùng VBScript).

- **Latest Release:** [`v2.0.7`](https://github.com/Benb251/rh-releases/releases/latest)
- **Checksums:** [`SHA256SUMS.txt`](./SHA256SUMS.txt)
- **Security & Footprint:** [`SECURITY.md`](./SECURITY.md)

## Cài đặt thủ công (khuyến nghị để kiểm tra trước khi chạy)

1. Tải `ch-local-setup-v2.0.7.zip` và `SHA256SUMS.txt` tại mục [**Releases**](https://github.com/Benb251/rh-releases/releases/latest).
2. Kiểm tra mã băm `SHA-256` khớp với [`SHA256SUMS.txt`](./SHA256SUMS.txt):
   ```powershell
   (Get-FileHash -LiteralPath .\ch-local-setup-v2.0.7.zip -Algorithm SHA256).Hash.ToLowerInvariant()
   ```
   Expected (`v2.0.7`):
   ```text
   dac2b08b4faa47654d40ff986370a76ab5f597f8ff7b0febac440bae0135e9ef
   ```
3. Đọc trước [`scripts/install.ps1`](./scripts/install.ps1) (bản giống hệt bên trong file `.zip`), giải nén và chạy `install.bat`.

## Cài nhanh (1 dòng PowerShell)

Script bootstrapper tải trực tiếp gói `.zip` từ GitHub Releases và tự đối chiếu `SHA-256` trước khi giải nén:
```powershell
irm https://rh.frogh.fun/install.ps1 | iex
```

## Kiểm tra sau khi cài

- Mở `http://127.0.0.1:11504` để nhập License Key và đăng nhập tài khoản ChatGPT (OAuth).
- Kiểm tra nhanh trạng thái stack bằng `%LOCALAPPDATA%\ch-local\status.bat` (hoặc `ch-core.exe --status`).
- Kiểm tra cổng lắng nghe nội bộ (chỉ bind `127.0.0.1`):
  ```powershell
  Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 11500,11504,11510 | Select-Object LocalAddress,LocalPort,OwningProcess
  ```

## Footprint & Gỡ cài đặt sạch

- **Thư mục cài đặt:** `%LOCALAPPDATA%\ch-local`
- **Tự khởi động:** `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` (`RHProxy`)
- **Cấu hình Codex:** `~/.codex/config.toml` (có backup `.bak-pre-chlocal-*`) và block đánh dấu trong `~/.codex/AGENTS.md`

Gỡ sạch toàn bộ bằng 1 dòng PowerShell (hoặc chạy `%LOCALAPPDATA%\ch-local\uninstall.bat` / xem [`scripts/uninstall.ps1`](./scripts/uninstall.ps1)):
```powershell
irm "https://rh.frogh.fun/setup.ps1?remove=1&lang=en" | iex
```
