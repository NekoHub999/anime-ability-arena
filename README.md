# NekoHub

Hub cho Anime Ability Arena, tách thành module để dễ bảo trì và build ra một
file duy nhất để phát hành.

## Cấu trúc

```
NekoHub/
  build.py                 # nối module → dist/NekoHub.lua
  src/
    00_head.lua            # service, Config, bảng trạng thái, HUB{running}
    core/
      anti_afk.lua         # chống AFK (Idled + ping 5 phút)
      game_hooks.lua       # hook Dash/Attack/Ragdoll, restoreAllGameHooks
      lobby_combat.lua     # combat trong sảnh, auto kill/attack, CanCollide
      esp.lua              # ESP, chams, infinite jump
      bindings.lua         # danh sách người chơi + phím tắt
      cleanup.lua          # dọn sạch & tắt hub
    lib/
      tele_common.lua      # notify dùng chung
      portal_guard.lua     # nhận diện cổng + né cổng (BFS có ngân sách)
      portal_learn.lua     # "học" vùng cổng từ màn hình join/queue
      anonymity.lua        # Tele Push, ẩn danh, tpStop
    tabs/
      tabs.lua             # toàn bộ nội dung 5 tab
    ui/
      toast.lua            # toast
      shell.lua            # ScreenGui, logo nổi, nút nổi, aimlock
      main_window.lua      # cửa sổ chính + topbar
      components.lua       # AddToggle/AddSlider/AddButton/...
  dist/NekoHub.lua         # KẾT QUẢ BUILD — file duy nhất để chạy/push
```

Thứ tự nối nằm ở `MODULES` trong `build.py`. **Không đổi tuỳ tiện**: module
sau dùng hàm cục bộ của module trước, và toàn bộ file phải nằm trong một
chunk vì main chunk của Luau chỉ có 200 register — vượt là script không
compile, menu không hiện.

## Build

```powershell
python build.py            # build + kiểm tra compile
python build.py --no-check # chỉ build
python build.py --remote   # build + so hash với bản trên GitHub
```

`build.py` ghi ra:

- `dist/NekoHub.lua` — bản phát hành
- `..\AnonyHub (2).lua` — bản phẳng cùng nội dung, cho loader cũ (nếu file tồn tại)

Nếu có `luau-compile` (mặc định `%TEMP%\luaucli\luau-compile.exe`, hoặc đặt
biến môi trường `LUAU_COMPILE`), build sẽ compile thử để bắt lỗi register
trước khi bạn push.

`--remote` tải file trên GitHub và so SHA-256 với bản local. Lệch nghĩa là
bạn chưa push bản mới (hoặc đang push nhầm file).

## Dọn dẹp

Tab **Cài đặt → DỌN DẸP** có hai nút:

- **Dọn sạch & tắt hub** — trả `CanCollide` về giá trị gốc, trả `WalkSpeed`,
  xoá `BodyVelocity`/`BodyAngularVelocity` do hub tạo, gỡ hook của game, ẩn
  ESP, trả tag/tên, nhả `CanTouch` của cổng, rồi đóng menu.
- **Dọn sạch nhân vật** — như trên nhưng hub vẫn chạy, menu vẫn còn.

Cùng logic đó cũng chạy khi:

- chạy lại script (bản mới tự dọn bản cũ trước khi khởi tạo),
- rời game / bị kick (`LocalPlayer.AncestryChanged`),
- gõ `NekoHubCleanup()` trong console.

Lưu ý: nếu executor **unload** script thì không có sự kiện nào bắn ra, nên
hãy bấm nút dọn trước khi unload nếu muốn nhân vật sạch.

## Ghi chú

- Không có bước obfuscation: Lua chỉ chạy được khi còn source, nên bất kỳ ai
  chạy script cũng dump lại được. Bản phát hành này là source sạch, có thể
  đọc và sửa.
- Phần "né cổng" chạy ở mọi chế độ; `Config.AllowLobbyTele` chỉ mở khoá vị
  trí trong sảnh, không tắt né cổng.
