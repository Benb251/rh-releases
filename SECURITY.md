# Security & Transparency Notes (RH Proxy `v2.0.21`)

Tài liệu này mô tả phạm vi hoạt động, footprint hệ thống, cách xác minh checksum và gỡ cài đặt của RH Proxy trên Windows 10/11.

## 1. Quyền hạn & Bề mặt truy cập
- **Không yêu cầu quyền Administrator**: toàn bộ cài đặt, chạy nền, Registry startup (`HKCU`) và gỡ cài đặt đều chạy ở quyền user hiện tại.
- **Không mở cổng LAN / Internet inbound**: dịch vụ nội bộ chỉ bind trên loopback `127.0.0.1`.
- **Không đọc dữ liệu ngoài phạm vi ứng dụng**: không đọc cookie trình duyệt, không quét file cá nhân, không ghi sửa ngoài `%LOCALAPPDATA%\ch-local`, `~/.codex/` và key startup `HKCU`.
- **Auto-update mặc định tắt (opt-in)**: mọi gói cập nhật đều bắt buộc khớp `SHA-256` từ manifest phát hành trước khi chạy.
- **Không dùng VBScript (`.vbs`)**: tương thích Windows Sandbox và Windows 11 24H2+.

## 2. Filesystem & Registry Footprint

| Thành phần | Đường dẫn | Mục đích |
|---|---|---|
| Binary & script điều khiển | `%LOCALAPPDATA%\ch-local` | Chứa `ch-core.exe`, `agent-local.exe`, script `.bat` và log tối giản |
| Tự khởi động Windows | `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` → `RHProxy` | Chạy ngầm dịch vụ ở user session |
| Cấu hình Codex CLI/Desktop | `~/.codex/config.toml` | Kết nối Codex vào dịch vụ cục bộ (luôn tạo bản sao lưu `.bak-pre-chlocal-*`) |
| Quy tắc trợ lý | `~/.codex/AGENTS.md` | Khối cấu hình riêng có thể gỡ sạch tự động khi uninstall |

## 3. Xác minh cài đặt thủ công
1. Tải `ch-local-setup-v2.0.21.zip` và [SHA256SUMS.txt](./SHA256SUMS.txt) từ [Releases](https://github.com/Benb251/rh-releases/releases/latest).
2. Đối chiếu `SHA-256`:
   ```powershell
   (Get-FileHash -LiteralPath .\ch-local-setup-v2.0.21.zip -Algorithm SHA256).Hash.ToLowerInvariant()
   Get-Content .\SHA256SUMS.txt
   ```
3. Giải nén và chạy `install.bat`.

## 4. Gỡ cài đặt sạch
- **1 dòng PowerShell**:
  ```powershell
  irm "https://rh.frogh.fun/setup.ps1?remove=1&lang=en" | iex
  ```
- **Thủ công**: chạy `uninstall.bat` trong `%LOCALAPPDATA%\ch-local` hoặc kiểm tra trước trong [scripts/uninstall.ps1](./scripts/uninstall.ps1).
