# GEIGER ONLINE & LAN CO-OP (v2.3.3) - HƯỚNG DẪN NGƯỜI CHƠI & XỬ LÝ LỖI (TIẾNG VIỆT + ENGLISH)

Tài liệu này gồm 2 phần:
- **PHẦN 1 (TIẾNG VIỆT)**: Hướng dẫn chơi chung 4G / Wi-Fi / P2P, cách tự tạo Máy chủ 4G riêng miễn phí và cách sửa mọi lỗi thường gặp.
- **PART 2 (ENGLISH)**: Complete Co-op Setup Guide, Free Private 4G Server Setup, and Player Troubleshooting FAQ.

---

# PHẦN 1: HƯỚNG DẪN DÀNH CHO NGƯỜI CHƠI (TIẾNG VIỆT)

## 1. Bắt Đầu Nhanh - 3 Cách Chơi Chung Cho Mọi Mạng

Sau khi cài Mod `geiger_lan_coop` và vào trong màn chơi (qua phần hướng dẫn tân thủ ban đầu), bấm biểu tượng **Bang hội / Chơi chung (3 hình người)** ở thanh dưới màn hình (hoặc phím `F7` trên máy tính) để mở bảng **CHƠI CÙNG BẠN BÈ - 4G & LAN**.

### Cách 1: Phòng Online 4G / Xuyên Mạng (Dễ Nhất - Không Cần Cài Thêm App)
Dùng khi hai người ở **khác nhà, bật 4G/5G Viettel / VNPT / FPT / Mobifone, hoặc khác cục Wi-Fi**, chơi chéo thoải mái giữa Điện thoại Android và Máy tính PC.
1. **Chủ phòng**: Bấm nút xanh lá **PHÒNG ONLINE (4G / INTERNET)** ở cột bên trái -> chọn bản lưu Online (xem Mục 1b bên dưới) -> nhận **Mã Phòng 7 ký tự** (ví dụ `K7M-4P9Q`).
2. **Bạn bè**: Ở cột bên phải (`2. VÀO PHÒNG BẠN BÈ`), chạm vào ô đen **[ CHẠM ĐỂ NHẬP MÃ ]**, gõ Mã `7` ký tự đó rồi bấm **ĐỒNG Ý**.

## 1b. Chế Độ Save Online Riêng & Quy Trình Duyệt Nhập Save Offline (Mới Từ v2.3.0)
Chế độ Online / Chơi chung hoạt động như một **chế độ lưu tách biệt hoàn toàn** so với bản lưu Offline chơi đơn của bạn:
- **Save Offline luôn được cất giữ an toàn**: Ngay khi bạn mở phòng hoặc vào phòng bạn bè, Mod tự động cất giữ bản lưu Offline chơi đơn sang thư mục an toàn (`offline_parked`) và tự động khôi phục lại Save Offline nguyên vẹn ngay khi bạn bấm **RỜI PHÒNG** (kể cả khi bị văng game giữa chừng, lần sau mở game Mod cũng tự khôi phục Save Offline cho bạn).
- **Lựa chọn cho Chủ phòng khi tạo phòng**:
  - **Tiếp tục / Tạo Save Online riêng**: Dùng nhân vật Online riêng (bắt đầu từ Lv.1 nếu là lần đầu), hoàn toàn không đụng tới Save Offline.
  - **Nhập Save Offline hiện tại vào Online**: Sao chép nhân vật và toàn bộ đồ đạc Offline hiện tại sang làm nhân vật Online của Chủ phòng (bản Offline gốc vẫn giữ nguyên không đổi).
- **Quy trình duyệt Save cho Người chơi vào phòng (Client)**:
  - Khi mới vào phòng lần đầu, người tham gia sẽ chơi bằng nhân vật Online sạch của phòng (Lv.1) hoặc tiếp tục nhân vật Online đã lưu trước đó trên máy Chủ phòng.
  - Nếu muốn mang nhân vật từ Save Offline của mình vào, người tham gia bấm nút **XIN ĐƯA SAVE VÀO** trong cửa sổ phòng.
  - **Chủ phòng** sẽ nhận ngay thông báo kèm thẻ vàng hiển thị Cấp độ, số loại đồ và phương tiện của người xin, cùng 2 nút **CHẤP NHẬN** và **TỪ CHỐI**:
    - Bấm **TỪ CHỐI**: Game gửi phản hồi lịch sự báo cho người kia biết và giữ họ ở nhân vật Online của phòng.
    - Bấm **CHẤP NHẬN**: Save Offline của người kia lập tức được nạp vào chế độ Online và đồng bộ về kho lưu của Chủ phòng.

### Cách 2: Chung Cục Wi-Fi Hoặc Phát Sóng Điện Thoại (Không Qua Máy Chủ - Ping 0ms)
Dùng khi ngồi cạnh nhau bắt chung 1 cục Wi-Fi hoặc 1 máy bật Điểm phát sóng di động (Hotspot) cho máy kia bắt.
1. **Chủ phòng**: Bấm **MỞ WI-FI / P2P** ở góc dưới bên trái -> nhận **Mã Phòng 9 ký tự** (ví dụ `S4N2-5DS76`).
2. **Bạn bè**: Nhìn khung **PHÒNG CÙNG WI-FI** góc dưới bên phải sẽ thấy phòng hiện lên tự động -> bấm **VÀO** ngay (hoặc nhập Mã `9` ký tự vào ô phía trên).

### Cách 3: Chơi Xuyên Mạng Qua Tailscale Hoặc Radmin VPN (Không Giới Hạn Lượt Chơi Vĩnh Viễn)
Dùng làm đường truyền P2P riêng ổn định lâu dài hoặc khi máy chủ 4G chung đang bảo trì / quá tải. Ngay cả khi nhà mạng 4G chặn kết nối trực tiếp, Tailscale vẫn tự động chuyển tiếp qua cụm máy chủ DERP miễn phí của Tailscale.
1. Cả hai máy tải ứng dụng miễn phí **Tailscale** (có trên Google Play và Windows tại https://tailscale.com/download) hoặc **Radmin VPN** (trên PC).
2. Đăng nhập chung một tài khoản / nhóm Tailscale và gạt nút **Connected (Bật)** trên cả hai máy.
3. **Chủ phòng**: Mở bảng Chơi chung -> bấm **MỞ WI-FI / P2P**. Nếu dòng chữ nhỏ phía trên Mã Phòng chưa ghi `TAILSCALE P2P` (hoặc `RADMIN VPN`), hãy bấm nút **ĐỔI MẠNG** ở góc trên cho tới khi chuyển sang đúng mạng Tailscale/Radmin, sau đó gửi **Mã Phòng 9 ký tự** cho bạn bè.
4. **Bạn bè**: Nhập Mã `9` ký tự đó vào ô **NHẬP MÃ PHÒNG** là vào thẳng phòng.

---

## 2. Cách Tự Tạo Máy Chủ 4G Riêng Miễn Phí (Không Lo Hết Lượt Của Máy Chủ Chung)

Máy chủ 4G mặc định dùng chung cho cả cộng đồng sử dụng gói miễn phí của Cloudflare (`100.000` lượt đồng bộ mỗi ngày, tự làm mới lúc `07:00 sáng` giờ Việt Nam). Nếu đông người chơi làm máy chủ chung đầy hạn mức trong ngày, nhóm của bạn có thể **tự tạo Máy chủ 4G riêng miễn phí 100%** chỉ trong 2 phút bằng 1 trong 2 cách sau:

### Lựa Chọn A: Máy Chủ Riêng Trên Máy Tính Windows (1 Cú Nhấp Chuột - Không Cần Tài Khoản)
Phù hợp khi trong nhóm có **1 người chơi trên PC** (bạn bè còn lại dùng điện thoại 4G hoàn toàn bình thường, không cần cài gì thêm):
1. Giải nén bộ `geiger_4g_selfhost_server_kit.zip` trên máy tính Windows (cần cài sẵn Node.js LTS miễn phí từ https://nodejs.org).
2. Nhấp đúp chạy file **`Start_4G_Server_PC.bat`**.
3. Cửa sổ đen sẽ tự mở đường truyền HTTPS cổng `443` không giới hạn lưu lượng và **tự động copy sẵn đường link** `https://xxxx-yyyy.trycloudflare.com` vào bộ nhớ tạm (giữ cửa sổ này mở trong lúc chơi).
4. Vào game trên PC -> mở **CHƠI CÙNG BẠN BÈ** -> bấm **CÀI ĐẶT** (góc trên phải) -> bấm **MÁY CHỦ** -> dán (`Ctrl+V`) đường link vừa copy vào ô trắng -> bấm **ĐỒNG Ý**.
5. Quay lại bấm **MỞ PHÒNG ONLINE (4G / INTERNET)** -> bấm nút **SAO CHÉP MÃ** rồi gửi toàn bộ dòng chữ đó qua Zalo / Discord / Messenger cho bạn bè!
   - **Điểm cực tiện (Mã Mời Thông Minh 1-Chạm)**: Dòng chữ sao chép ra có dạng `https://xxxx-yyyy.trycloudflare.com#K7M-4P9Q` (đã gói chung cả Máy chủ riêng lẫn Mã Phòng). **Bạn bè trên điện thoại KHÔNG cần vào mục Cài đặt**, chỉ cần copy tin nhắn Zalo/Discord đó rồi **dán thẳng vào ô NHẬP MÃ PHÒNG** ngoài màn hình chính, bấm **ĐỒNG Ý** là tự lưu máy chủ và vào phòng ngay!

### Lựa Chọn B: Máy Chủ Riêng Chạy 24/7 Trên Cloudflare (Miễn Phí 0 Đồng - Tắt PC Vẫn Chơi Được Cho Cả Nhóm Điện Thoại)
Phù hợp cho nhóm toàn bộ đều chơi bằng Điện thoại hoặc muốn có 1 link cố định vĩnh viễn không bao giờ đổi:
1. Tạo 1 tài khoản miễn phí tại https://dash.cloudflare.com (chọn gói **Free 0 USD**, không cần thẻ ngân hàng). Vào mục **Workers & Pages** đặt tên miền phụ `*.workers.dev` miễn phí lần đầu.
2. Nếu có máy tính: mở bộ `geiger_4g_selfhost_server_kit.zip`, nhấp đúp chạy **`Deploy_Cloudflare_Free_24_7.bat`**, đăng nhập trình duyệt khi được hỏi -> nhận ngay link cố định vĩnh viễn `https://geiger-online-relay.<tên-bạn>.workers.dev`.
   *(Nếu chỉ dùng điện thoại hoặc làm trên web: tạo một Worker mới trên trang Cloudflare Dashboard, dán nội dung file `cloudflare_worker.js` vào và gắn Durable Object `RELAY_HUB -> GeigerRelayHub` theo đúng `wrangler.toml` rồi bấm Deploy).*
3. Với hạn mức miễn phí `100.000` lượt/ngày và `~28,8` giờ hoạt động/ngày dùng riêng cho chỉ `2 - 4` anh em trong nhóm bạn, máy chủ riêng này chạy xuyên ngày đêm không bao giờ hết lượt!
4. Dán link `https://geiger-online-relay.<tên-bạn>.workers.dev` vào **CÀI ĐẶT -> MÁY CHỦ** một lần duy nhất (game tự nhớ vĩnh viễn cho các lần sau).
5. *Cách quay về Máy chủ cộng đồng mặc định bất cứ lúc nào*: Vào **CÀI ĐẶT -> MÁY CHỦ** -> bấm nút **XÓA HẾT** cho ô nhập trống trơn -> bấm **ĐỒNG Ý**.

---

## 3. Cách Dùng Các Tính Năng Chơi Chung Trong Phòng

- **Tự Động Đồng Bộ Tên Nhân Vật Offline (Mới Từ v2.3.1)**: Tên nhân vật bạn đặt sẵn trong chế độ Offline (ở Menu chính -> Hồ sơ -> **Đổi tên** hoặc bấm trực tiếp thanh tên trên đầu màn hình **Nhân vật / Trang bị**) sẽ tự động gộp vào tên Co-op ngay khi cài Mod; đổi tên trong Co-op cũng tự cập nhật ngược lại vào ô lưu Offline.
- **Nhìn bạn bè di chuyển trực tiếp trên Bản Đồ**: Sau khi vào phòng, bấm nút đỏ **`X`** đóng bảng lại để ra bản đồ sinh tồn — bạn sẽ thấy icon nhân vật của bạn bè di chuyển theo thời gian thực kèm khung chat thu gọn góc dưới trái. Muốn tìm bạn đang ở đâu trên bản đồ rộng, mở bảng phòng bấm **VỊ TRÍ**.
- **Gửi BẤT KỲ vật phẩm nào (kể cả Siêu xe tải BelAZ, đồ nhiệm vụ và súng/giáp Mod)**:
  - *Cách nhanh trong bảng*: Bấm nút **TẶNG ĐỒ** ngay cạnh tên bạn bè (hoặc nút **GỬI ĐỒ NHANH** ở thanh dưới), chọn số lượng `x1 / x5 / x25 / x100` rồi bấm **GỬI**.
  - *Cách thả đất giống hệt bản Online gốc*: Mở Túi đồ vứt các món muốn cho xuống đất -> mở tab đồ dưới đất -> bấm nút **Gói hàng** ở góc trên để đóng gói toàn bộ gửi cho bạn bè.
  - *Cách nhận đồ*: Khi bạn bè gửi đồ, góc phải màn hình ngoài bản đồ sẽ sáng lên nút vàng **`BƯU KIỆN (1)`** -> chạm 1 lần vào nút đó rồi bấm **Nhận**.
- **Gọi bạn bè vào đánh trận cùng nhau (Co-op Battle)**: Hai người di chuyển đứng gần nhau trên bản đồ thế giới (trong vòng khoảng `7,5 km`). Khi một người bước vào trận chiến, ở màn hình chuẩn bị trước trận bấm vào ô dấu **`+`** đồng đội để triệu hồi nhân vật thật cùng vũ khí/giáp đang mặc của bạn bè vào đánh phụ!
- **Nhặt đồ nhà cửa riêng biệt**: Mỗi người chơi có tiến độ lục soát thành phố riêng, không sợ bạn bè đi trước "vơ vét" sạch đồ trong nhà của bạn.

---

## 4. Xử Lý Tất Cả Lỗi Thường Gặp (Troubleshooting FAQ)

### Lỗi 1: Báo `"Mod parity mismatch"` (Missing / Extra / Version mismatch / World mismatch)
- **Nguyên nhân**: Hệ thống bảo vệ chống hỏng file lưu yêu cầu Chủ phòng và người vào phòng phải bật **giống hệt nhau các Mod có thêm đồ/vũ khí/bản đồ** và cùng phiên bản Mod.
- **Lưu ý quan trọng về Việt hóa**: Mod **`Vietnamese Translation (Tiếng Việt 100%)`** được miễn trừ hoàn toàn — một máy bật Tiếng Việt và một máy để Tiếng Anh vẫn vào phòng chơi chung với nhau bình thường!
- **Cách sửa**: Đọc dòng báo lỗi đỏ ở đáy bảng:
  - `Missing: ten_mod@1.0.0` -> Máy bạn đang thiếu hoặc chưa bật mod đó, hãy cài/bật thêm cho khớp với Chủ phòng.
  - `Extra: ten_mod@1.0.0` -> Máy bạn đang bật dư mod mà Chủ phòng không cài, hãy tắt mod đó đi.
  - `Version mismatch` -> Hai máy cài khác phiên bản cùng 1 mod, hãy cập nhật cùng bản `.zip`.
  - `World mismatch` -> Một người đang ở bản đồ cốt truyện gốc (`vanilla`), người kia đang ở bản đồ Sandbox.

### Lỗi 2: Báo `"Máy chủ 4G chung đã hết lượt miễn phí hôm nay"` (Lỗi 429 / Quota)
- **Nguyên nhân**: Máy chủ 4G miễn phí dùng chung đã chạy hết `100.000` lượt đồng bộ trong ngày (sẽ tự động mở lại vào `07:00 sáng` hôm sau). File lưu của bạn hoàn toàn an toàn.
- **Cách sửa ngay lập tức**:
  1. Tự bật **Máy chủ 4G riêng miễn phí** theo Mục 2 ở trên (chạy `Start_4G_Server_PC.bat` trên PC hoặc tạo Cloudflare Worker cá nhân), HOẶC
  2. Chuyển sang cài app **Tailscale** rồi bấm **MỞ WI-FI / P2P** để chơi không giới hạn.

### Lỗi 3: Báo `"Online Room Code not found or closed"` / `"Không tìm thấy Mã Phòng Online"`
- **Nguyên nhân & Cách sửa**:
  1. **Chủ phòng thu nhỏ game (ra màn hình chính điện thoại / khóa máy) quá 35 giây**: Android và iOS tự đóng băng mạng của game chạy ngầm nên phòng Online tự đóng sau `35` giây không có tín hiệu. Chủ phòng chỉ cần mở lại game, bấm **MỞ PHÒNG ONLINE** lấy mã mới và giữ màn hình game mở khi chơi.
  2. **Chủ phòng đang dùng Máy chủ 4G riêng nhưng bạn bè chỉ gõ 7 chữ cái**: Nếu Chủ phòng dùng Máy chủ riêng, Chủ phòng hãy bấm nút **SAO CHÉP MÃ** và gửi nguyên cả dòng `https://...#XXX-XXXX` để bạn bè dán vào ô **NHẬP MÃ PHÒNG** (lần đầu dán xong game của bạn bè sẽ tự đồng bộ theo Máy chủ riêng đó).
  3. **Gõ nhầm Mã 9 ký tự của Wi-Fi/P2P sang Online (hoặc ngược lại)**: Mã Online 4G luôn có đúng **7 ký tự** (`XXX-XXXX`), còn Mã Wi-Fi / Tailscale P2P luôn có đúng **9 ký tự** (`XXXX-XXXXX`).

### Lỗi 4: Dùng Wi-Fi / Phát sóng / Tailscale / Radmin (Mã 9 ký tự) báo `"Could not reach room"`
- **Nguyên nhân & Cách sửa**:
  1. **Máy Chủ phòng có nhiều card mạng ảo (Radmin + Tailscale + Wi-Fi)**: Khi mở phòng bằng **MỞ WI-FI / P2P**, Chủ phòng hãy bấm nút **ĐỔI MẠNG** ở góc trên bên phải bảng phòng cho tới khi dòng chữ góc trên bên trái hiện đúng tên mạng đang dùng chung với bạn bè (ví dụ `TAILSCALE P2P` hoặc `RADMIN VPN`), sau đó mới đọc Mã `9` ký tự mới cho bạn.
  2. **Tường lửa Windows (Windows Defender Firewall) chặn `DayR.exe`**: Trên máy tính Windows, khi mở phòng lần đầu Windows sẽ hỏi quyền mạng cho `DayR.exe` — hãy tích chọn **cả 2 ô Private networks và Public networks** rồi bấm **Allow access**.
  3. **Wi-Fi quán cà phê / ký túc xá bật chặn nội bộ (AP Isolation)**: Các cục Wi-Fi công cộng thường chặn không cho 2 điện thoại nhìn thấy nhau. Hãy chuyển sang bấm nút xanh **MỞ PHÒNG ONLINE (4G / INTERNET)** (Mã `7` ký tự) sẽ xuyên qua được ngay!

### Lỗi 5: Báo `"Sai Mật khẩu phòng"` hoặc `"Wrong PIN for stored profile"`
- **Sai Mật khẩu phòng**: Chủ phòng có đặt mật khẩu khóa phòng. Bạn hãy bấm nút **CÀI ĐẶT** (góc trên phải) -> bấm **MẬT KHẨU** -> nhập đúng mật khẩu Chủ phòng đặt rồi vào lại.
- **Wrong PIN / Trùng ID nhân vật**: Mỗi máy tự sinh một Mã định danh (`MÃ MÁY`) và `MÃ PIN` 4 số để bảo vệ nhân vật đã lưu trên Chủ phòng. Nếu bạn nhân bản (clone) 2 giả lập từ cùng 1 file gốc khiến 2 máy bị trùng hệt `MÃ MÁY`, hãy vào **CÀI ĐẶT -> MÃ MÁY** đổi tên khác đi một chữ số là vào được ngay.

### Lỗi 6: Sợ mất nhân vật chơi đơn (Offline Save) khi chơi Online?
- Chế độ Online sử dụng bản lưu tách biệt hoàn toàn. Ngay khi bạn mở phòng hoặc vào phòng, Mod tự động cất giữ bản lưu Offline chơi đơn (kể cả dữ liệu các mod khác `moddata_*.json`) và tự động khôi phục lại Save Offline khi bạn bấm **RỜI PHÒNG** hoặc khởi động lại sau khi văng ứng dụng. Ngoài ra vẫn có nút **KHÔI PHỤC SAVE OFFLINE CHƠI ĐƠN** ở cột trái nếu bạn cần khôi phục thủ công.

---
---

# PART 2: PLAYER SETUP & TROUBLESHOOTING GUIDE (ENGLISH)

## 1. Quick Start - 3 Ways to Play Together

After installing `geiger_lan_coop` and loading into your save (past the initial tutorial), tap the **Clan / Social icon (3 survivors)** on the bottom HUD bar (or press `F7` on PC) to open **PLAY WITH FRIENDS - 4G & LAN**.

### Method 1: Online 4G / Internet Room (Easiest - Zero Extra Apps)
Best when friends are in different homes, on **4G/5G Mobile Data**, or on different ISPs/Wi-Fi routers (cross-play supported between Android and Windows PC).
1. **Host**: Tap the green **ONLINE ROOM (4G / INTERNET)** button on the left card, pick your Online save mode (see Section 1b below), and share the **7-character Room Code** (for example `K7M-4P9Q`).
2. **Friend**: On the right card (`2. JOIN A FRIEND`), tap **[ TAP TO ENTER CODE ]**, enter that `7`-character Code, and tap **CONFIRM**.

## 1b. Dedicated Online Save Mode, Host-Approved Import & Offline Name Sync (v2.3.1)
- **Automatic Offline Character Name Merge**: Any survivor name set in base Offline mode (Main Menu -> Profile -> **Change Name** or the top header name plate inside the in-game **Equipment / Character** window) automatically merges into Co-op when `geiger_lan_coop` is installed; renaming inside Co-op writes back to your Offline slot automatically.
Online / Co-op mode runs on its own **separate save slot** completely isolated from your Offline single-player save:
- **Offline Save Always Protected**: The moment you host or join a room, your Offline single-player save (including all other mods' `moddata_*.json`) is safely parked in `Documents/geiger_lan/offline_parked/` and automatically restored as soon as you tap **LEAVE** (or automatically on next launch if the app crashed mid-session).
- **Host Choice When Opening a Room**:
  - **Continue / Start Separate Online Save**: Play your dedicated Online survivor (starts fresh at Lv.1 the first time) without touching your Offline save.
  - **Import Current Offline Save Into Online**: Copies your current Offline survivor and gear into Online mode as Host while keeping your original Offline save untouched.
- **Joining Friend Offline Save Import Request (Accept / Reject)**:
  - Joining players start on their saved Online character on that Host (or a clean Lv.1 Online survivor on first join).
  - If a friend wants to bring their Offline save into the room, they tap **REQUEST IMPORT** in the Connected Room view.
  - The **Host** receives an instant notification banner displaying the friend's Level, item stack count, and transport with **ACCEPT** and **REJECT** buttons:
    - **REJECT**: Sends a clear decline reply to the friend and keeps them on the room's Online save.
    - **ACCEPT**: Loads the friend's Offline save into their Online session and syncs it immediately into the Host Vault.

### Method 2: Same Wi-Fi or Mobile Hotspot (Zero Server - 0ms Local Ping)
Best when sitting nearby on the same Wi-Fi router or connected to one player's Phone Hotspot.
1. **Host**: Tap **OPEN WI-FI / P2P** on the bottom-left card to get a **9-character Room Code** (for example `S4N2-5DS76`).
2. **Friend**: Look at **SAME WI-FI ROOMS** on the bottom-right — the room appears automatically so you can tap **JOIN** in one tap (or type the `9`-character Code above).

### Method 3: Tailscale or Radmin VPN P2P (Unlimited Forever Across Any Network)
Best for marathon sessions with zero daily server limits or whenever the public 4G Relay is busy. Even behind strict mobile carrier CGNAT, Tailscale automatically relays traffic through Tailscale's own free global DERP servers.
1. Both players install free **Tailscale** (Android / Windows / iOS / macOS at https://tailscale.com/download) or **Radmin VPN** (Windows PC).
2. Sign into the same Tailscale group/account and toggle Tailscale **Connected** on both devices.
3. **Host**: Open the Co-op window and tap **OPEN WI-FI / P2P**. If the badge above the Room Code does not say `TAILSCALE P2P` (or `RADMIN VPN`), tap **SWITCH IP** at the top of the room banner until it selects your Tailscale/Radmin adapter, then share the **9-character Room Code**.
4. **Friend**: Enter that `9`-character Room Code into **ENTER ROOM CODE** and join.

---

## 2. How to Set Up Your Own Free Private 4G Server ($0 Forever)

The default community 4G Server runs on Cloudflare's Free Plan (`100,000` sync requests per day, resetting daily at `00:00 UTC`). If high community traffic uses up the public server's daily quota, your squad can spin up a **100% free private 4G Server** in 2 minutes using either option below:

### Option A: 1-Click Windows PC Private Server (Zero Account, Zero Signup, Unlimited Traffic)
Ideal if **one player in your group plays on a Windows PC** (friends on Android 4G phones join with zero extra apps):
1. Extract `geiger_4g_selfhost_server_kit.zip` on Windows (requires free Node.js LTS from https://nodejs.org).
2. Double-click **`Start_4G_Server_PC.bat`**.
3. The console automatically opens an unlimited HTTPS Port-`443` Cloudflare tunnel and **auto-copies your `https://xxxx-yyyy.trycloudflare.com` URL to your Windows Clipboard** (keep this window open while playing).
4. In Day R -> **PLAY WITH FRIENDS** -> tap **SETTINGS** (top-right) -> tap **SERVER** -> paste (`Ctrl+V`) the URL -> tap **CONFIRM**.
5. Go back, tap **OPEN 4G / ONLINE ROOM**, and tap **COPY CODE** to send the copied invite to your friends on Discord / Messenger!
   - **One-Paste Smart Invite**: When a custom server is active, **COPY CODE** automatically copies `https://xxxx-yyyy.trycloudflare.com#K7M-4P9Q` (bundling your Server URL + Room Code together). **Your mobile friends do NOT need to open Settings** — they simply paste that single message straight into **ENTER ROOM CODE** and tap **CONFIRM**!

### Option B: Free 24/7 Personal Cloudflare Worker ($0/Month - Runs 24/7 Even With PC Turned Off)
Ideal for **phone-only groups** or squads who want one permanent URL that never changes:
1. Create a free Cloudflare account at https://dash.cloudflare.com (**Free $0 plan**, no credit card required) and claim your free `*.workers.dev` subdomain under **Workers & Pages**.
2. On a PC, double-click **`Deploy_Cloudflare_Free_24_7.bat`** inside `geiger_4g_selfhost_server_kit.zip`, sign in via the browser prompt, and receive your permanent URL `https://geiger-online-relay.<your-name>.workers.dev`.
   *(Without a PC, you can paste `cloudflare_worker.js` directly in the Cloudflare mobile/web dashboard and bind Durable Object `RELAY_HUB -> GeigerRelayHub` matching `wrangler.toml`).*
3. Because Cloudflare's free daily quota (`100,000` requests/day and `~28.8` active hours/day) belongs solely to your `2 - 4` friends, your private server runs non-stop every day for free.
4. Paste your `https://geiger-online-relay.<your-name>.workers.dev` URL once into **SETTINGS -> SERVER** (saved permanently).
5. *How to reset back to the Default Community Server anytime*: Open **SETTINGS -> SERVER**, tap **CLEAR ALL** so the box is empty, and tap **CONFIRM**.

---

## 3. Troubleshooting Common Player Problems

### Problem 1: `"Mod parity mismatch"` (Missing / Extra / Version mismatch / World mismatch)
- **Cause**: To prevent save corruption and missing-item crashes, Host and Clients must run the exact same gameplay mods and mod versions.
- **Language Mod Exemption**: Pure translation mods like **`Vietnamese Translation`** are automatically exempted — English and Vietnamese players can join the same room freely!
- **Fix**: Read the red message at the bottom of the Co-op window:
  - `Missing: mod_id@1.0.0` -> Enable or install that mod to match the Host.
  - `Extra: mod_id@1.0.0` -> Disable that extra mod that the Host is not using.
  - `Version mismatch` -> Update both devices to the exact same `.zip` version.
  - `World mismatch` -> Both players must be in the same world type (both in `vanilla` story map or both in the same `sandbox` map).

### Problem 2: `"4G Server reached today's free limit"` (HTTP 429 / Quota Error)
- **Cause**: The shared community 4G Server reached Cloudflare's `100,000` daily free request cap (resets automatically at `00:00 UTC`). Your local save is completely safe.
- **Instant Fix**: Run your own free private 4G Server (Section 2 above) OR switch to **Tailscale P2P** (`OPEN WI-FI / P2P`) with zero daily limits.

### Problem 3: `"Online Room Code not found or closed"`
- **Causes & Fixes**:
  1. **Host minimized Day R on mobile for over 35 seconds**: Android/iOS suspends background app networking, which closes idle rooms after `35` seconds. Host simply re-opens Day R, taps **OPEN 4G / ONLINE ROOM** for a fresh code, and keeps Day R on screen while hosting.
  2. **Host is using a custom Private Server, but Friend only typed the 7-letter code**: Host should tap **COPY CODE** and send the full `https://...#XXX-XXXX` Smart Invite so Friend pastes the whole string into **ENTER ROOM CODE**.
  3. **Mixing up 7-char vs 9-char codes**: Online 4G codes are always **7 characters** (`XXX-XXXX`); Wi-Fi / Tailscale P2P codes are always **9 characters** (`XXXX-XXXXX`).

### Problem 4: `"Could not reach room"` on Wi-Fi / Hotspot / Tailscale / Radmin (`9`-character Code)
- **Causes & Fixes**:
  1. **Multiple virtual VPN adapters on Host**: Tap **SWITCH IP** on the top room banner until the network label shows `TAILSCALE P2P` (`100.x.y.z`) or `RADMIN VPN` (`26.x.y.z`), then share the updated `9`-character Code.
  2. **Windows Defender Firewall blocking `DayR.exe`**: Allow `DayR.exe` through Windows Firewall for **both Private and Public networks**.
  3. **Public Cafe / Hotel / Dorm Wi-Fi AP Isolation**: Public routers block device-to-device LAN packets — tap **OPEN 4G / ONLINE ROOM** (`7`-character code) instead.

### Problem 5: `"Wrong Room Password"` or `"Wrong PIN for stored profile"`
- **Wrong Room Password**: The Host locked the room with a password. Tap **SETTINGS -> PASSWORD**, enter the Host's password, and join again.
- **Wrong PIN / Duplicate Clone ID**: Every device auto-generates an Account ID and 4-digit PIN to protect saved characters on the Host. If you cloned two Android emulator instances that share the exact same Account ID, open **SETTINGS -> ID** on the second instance and change one character.

### Problem 6: Protecting & Restoring Your Offline Single-Player Save
- Online mode runs in a completely separate save slot. Whenever you host or join a room, your Offline save (including other mods' `moddata_*.json`) is safely parked and automatically restored when you tap **LEAVE** (or automatically on next launch after an unexpected crash). A manual **RESTORE MY OFFLINE SAVE** button is also available on the start screen.
