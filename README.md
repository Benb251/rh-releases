# ch-local (rh.frogh.fun)

Gói cài đặt 1 lệnh cho Windows 10/11 (không cần quyền Admin, không cần cài sẵn Node.js).

## Cài đặt nhanh (1 dòng PowerShell)
```powershell
irm https://rh.frogh.fun/install.ps1 | iex
```

Hoặc tải file `.zip` tại mục **Releases**, giải nén và chạy `install.bat`.

## Kích hoạt sau khi cài
1. Mở `http://127.0.0.1:11504` để nhập License Key (khóa cố định 1 key / 1 máy) và đăng nhập tài khoản ChatGPT (OAuth).
2. Mở lại Codex Desktop / CLI và sử dụng bình thường.
3. Kiểm tra trạng thái bất kỳ lúc nào bằng `status.bat` trong `%LOCALAPPDATA%\ch-local`.
