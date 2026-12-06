# Hướng dẫn cài đặt Geiger Mod Loader + Geiger Launcher trên macOS và Linux

> File này chia thành 3 tin nhắn Discord cho cộng đồng **Geiger Modding**, mỗi phần dưới 2000 ký tự.
> Cách dùng: copy từ tiêu đề của phần cần gửi đến trước dòng `---` tiếp theo.

---

## 1/3 - Giới thiệu & Tải về cho macOS / Linux

# GEIGER MOD LOADER - MACOS & LINUX LAUNCHER (FORGE CORE V4.0)
**Hướng dẫn cài đặt | gói game hỗ trợ 1.920.1.2+**

**LƯU Ý QUAN TRỌNG**
Sản phẩm này **MIỄN PHÍ 100% CHO CỘNG ĐỒNG** (VinhElysia / Geiger Modding, giấy phép phi thương mại — nghiêm cấm mua bán). Nếu ai thu tiền bán cho bạn thì bạn đã bị lừa đảo!
Chỉ dùng mod/save với hồ sơ offline. Toàn bộ gói mod `.zip` và bản lưu `.zip` tương thích 100% qua lại giữa **Android, Windows, macOS và Linux**.

**Tải về (chỉ tải từ GitHub chính thức):**
https://github.com/vinhelysia/geiger-mod-loader/releases
- `Geiger-Launcher-macOS-universal.dmg` (hoặc `.tar.gz`) -> macOS (hỗ trợ cả chip Apple Silicon M1/M2/M3/M4 và Intel)
- `Geiger-Launcher-Linux-x86_64.tar.gz` -> Linux 64-bit (Ubuntu, Linux Mint, Debian, Fedora, Arch, SteamOS / Steam Deck)
- Gói game gốc `.xapk` miễn phí (`1.920.1.2+`): tải tại [Uptodown](https://day-r.en.uptodown.com/android) hoặc [APKPure](https://apkpure.com/day-r-survival-last-survivor/com.gm_shaber.dayr).

---

## 2/3 - Cài đặt trên macOS (M1–M4 & Intel)

**Yêu cầu:** macOS 11 Big Sur trở lên, trống khoảng 2 GB dung lượng đĩa, có mạng ở lần cài đầu.

**Các bước thực hiện:**
1. Tạo một thư mục riêng trong máy (ví dụ `~/Geiger/`), mở file `.dmg` (hoặc giải nén `.tar.gz`) và chép `Geiger Launcher` vào thư mục đó.
2. Do bản cộng đồng miễn phí không mua chứng chỉ Apple trả phí, ở lần mở đầu tiên nếu macOS báo chặn Gatekeeper, hãy mở **Terminal** và chạy lệnh gỡ cờ cách ly:
   `xattr -cr ~/Geiger`
   (Hoặc giữ phím **Control + click chuột phải** vào app -> chọn **Open**).
3. Mở **Geiger Launcher**, bấm **EN | VI** góc trên để chuyển sang Tiếng Việt.
4. Kéo-thả file game `.xapk` / `.apk` vào cửa sổ rồi bấm **CÀI & CHƠI**.
   - Launcher sẽ tự tải gói Solar2D macOS, tự gắn ổ đĩa ngầm, cài đủ bộ plugin Universal (`utf8`, `bit`, `memoryBitmap`, `geiger_native`), giải nén `pc-runtime` và mở game.
   - Từ lần sau chỉ cần mở **Geiger Launcher** -> bấm **CHƠI NGAY**.

---

## 3/3 - Cài đặt trên Linux & Steam Deck

**Yêu cầu:** Linux 64-bit (`glibc 2.35+`: Ubuntu 22.04+, Mint 21+, Debian 12+, Fedora, Arch, Pop!_OS, SteamOS).

**Bước 1 — Cài môi trường chạy game (chỉ làm 1 lần duy nhất, chọn 1 trong 2 cách):**
- **Cách A (Khuyên dùng cho Ubuntu/Snap — chạy Solar2D gốc):**
  `sudo snap install solar2d --classic`
- **Cách B (Dùng chung cho mọi bản Linux & Steam Deck qua Wine):**
  - Ubuntu / Mint / Debian: `sudo apt install wine`
  - Fedora: `sudo dnf install wine`
  - Arch / Manjaro: `sudo pacman -S wine`

**Bước 2 — Chạy Geiger Launcher & Vào game:**
1. Giải nén `Geiger-Launcher-Linux-x86_64.tar.gz` vào thư mục riêng (ví dụ `~/Geiger/`):
   `mkdir -p ~/Geiger && tar -xzf Geiger-Launcher-Linux-x86_64.tar.gz -C ~/Geiger`
2. (Tùy chọn) Tạo biểu tượng ngoài Menu ứng dụng:
   `~/Geiger/install-desktop-shortcut.sh`
3. Mở `~/Geiger/Geiger-Launcher`, kéo-thả gói `.xapk` / `.apk` vào cửa sổ rồi bấm **CÀI & CHƠI**.
   - Nếu máy có Solar2D gốc, launcher tự đồng bộ plugin `.so` và chạy thẳng bản Linux.
   - Nếu máy cài Wine, launcher tự tải runtime portable bằng Rust và khởi chạy 1 chạm mà không cần biên dịch gì thêm.
4. **Chuyển Save & Cài Mod:** Dùng tab **KHO MOD** và **LƯU GAME** (`Xuất Save .zip` / `Nhập Save .zip`) y hệt trên Windows và Android.
