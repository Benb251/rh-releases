# Security & Transparency Notes (`ch-local` / RH Proxy `v2.0.2`)

Tài liệu này mô tả chính xác phạm vi hoạt động, footprint hệ thống, cách xác minh checksum/cổng nội bộ và các giới hạn bảo mật của `ch-local` trên Windows 10/11.

## 1. Quyền hạn & Bề mặt truy cập
- **Không yêu cầu quyền Administrator**: toàn bộ cài đặt, chạy nền, Registry startup (`HKCU`), và gỡ cài đặt đều chạy ở quyền user hiện tại.
- **Không mở cổng LAN / Internet inbound**: tất cả service nội bộ chỉ bind trên loopback `127.0.0.1` (`11500`, `11504`, `11510`).
- **Không đọc dữ liệu ngoài phạm vi ứng dụng**: không đọc cookie trình duyệt, không quét file cá nhân, không ghi sửa ngoài `%LOCALAPPDATA%\ch-local`, `~/.codex/`, và key startup `HKCU` dưới đây.
- **Auto-update mặc định tắt (opt-in)**: `ch-core.exe` trả `auto = false` khi chưa có `auto-update.json` và không tự tải/cập nhật ngầm trừ khi người dùng chủ động bật trong Admin UI (`127.0.0.1:11504`) hoặc bấm cập nhật thủ công; mọi gói tải về đều bắt buộc khớp `SHA-256` từ manifest phát hành trước khi chạy.
- **Không dùng VBScript (`.vbs`)**: từ `v1.5.6` / `v2.0.0`, toàn bộ khâu cài đặt, tự khởi động và cập nhật đều dùng PowerShell/Registry và binary Go thuần, tương thích Windows Sandbox và Windows 11 24H2+.

## 2. Filesystem & Registry Footprint
Khi cài đặt, `ch-local` chỉ tạo/cập nhật các vị trí sau (có thể kiểm tra trước trong [scripts/install.ps1](./scripts/install.ps1)):

| Thành phần | Đường dẫn | Mục đích |
|---|---|---|
| Binary & script điều khiển | `%LOCALAPPDATA%\ch-local` | Chứa `ch-core.exe`, `agent-local.exe`, các script `.bat`, và log cục bộ |
| Tự khởi động Windows | `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` → `RHProxy` | Chạy ngầm `ch-core.exe --supervisor` ở user session |
| Cấu hình Codex CLI/Desktop | `~/.codex/config.toml` | Trỏ `openai_base_url` về `http://127.0.0.1:11500/v1` (luôn tự tạo bản sao lưu `.bak-pre-chlocal-*` trước khi ghi) |
| Quy tắc model phụ | `~/.codex/AGENTS.md` | Chèn/cập nhật block đánh dấu `<!-- BEGIN ch-local-tiering -->...<!-- END ch-local-tiering -->` (giữ nguyên nội dung sẵn có) |

## 3. Xác minh cài đặt thủ công (khuyến nghị)
Thay vì chạy trực tiếp `irm ... | iex`, bạn có thể tự tải và kiểm tra từng bước:
1. Tải `ch-local-setup-v2.0.2.zip` và [SHA256SUMS.txt](./SHA256SUMS.txt) từ [Releases](https://github.com/Benb251/rh-releases/releases/latest).
2. Đối chiếu `SHA-256` bằng PowerShell:
   ```powershell
   (Get-FileHash -LiteralPath .\ch-local-setup-v2.0.2.zip -Algorithm SHA256).Hash.ToLowerInvariant()
   Get-Content .\SHA256SUMS.txt
   ```
3. Giải nén file `.zip`, kiểm tra nội dung [scripts/install.ps1](./scripts/install.ps1), rồi chạy `install.bat` (hoặc `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1`).

## 4. Kiểm tra các cổng đang lắng nghe nội bộ
Chạy lệnh sau trong PowerShell để xác nhận toàn bộ socket `Listen` của `ch-local` chỉ nằm trên `127.0.0.1`:
```powershell
Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 11500,11504,11510 | Select-Object LocalAddress,LocalPort,OwningProcess
```

## 5. Lưu ý dữ liệu & môi trường NDA
- `ch-local` hoạt động như một local proxy/relay cho Codex: request suy luận từ Codex đi qua `127.0.0.1:11500` → `127.0.0.1:11510` trước khi tới upstream (`chatgpt.com`), và kiểm tra lease/license với `https://rh.frogh.fun`.
- **Khuyến nghị**: đối với mã nguồn hoặc tài liệu thuộc dự án **NDA nghiêm ngặt** hoặc môi trường doanh nghiệp cấm dùng proxy bên thứ ba, hãy tách biệt profile/máy ảo hoặc gỡ cài đặt trước khi thao tác.

## 6. Gỡ cài đặt sạch
- **1 dòng PowerShell**:
  ```powershell
  irm "https://rh.frogh.fun/setup.ps1?remove=1&lang=en" | iex
  ```
- **Thủ công**: chạy `uninstall.bat` trong `%LOCALAPPDATA%\ch-local` hoặc kiểm tra trước trong [scripts/uninstall.ps1](./scripts/uninstall.ps1). Cả hai cách đều dừng tiến trình `ch-core`/`agent-local`, xóa key `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run\RHProxy`, dọn file `.vbs` cũ (nếu nâng cấp từ bản cũ), gỡ block quản lý khỏi `~/.codex/config.toml` & `AGENTS.md`, và xóa `%LOCALAPPDATA%\ch-local`.
