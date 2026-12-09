# Kenzora — Proje Kuralları ve Mimari Sınırlar

- **Proje Adı:** Kenzora 13 (Sistem ID: `kenzora`)
- **Lisans:** GNU General Public License v3.0 (`GPL-3.0`)
- **Taban ve Masaüstü:** **Debian 13 (`trixie`)**, klasik değiştirilebilir (mutable) `.deb` / `apt` mimarisi ve varsayılan masaüstü olarak **Budgie Desktop** (`budgie-desktop`, `budgie-desktop-environment`, `lightdm`, `slick-greeter`).
- **Kesin Yasaklar:** Kenzora tamamen bağımsız bir dağıtımdır. Kōon OS'ten hiçbir paket, servis, yapılandırma, `koon-*` ön ekli araç veya Fedora / Atomic / `bootc` / `rpm-ostree` mantığı bu repoya taşınmayacaktır. Eski Ubuntu tabanına ait kalıntılar repoda tutulmayacaktır.
- **Paket ve Uygulama Politikası:**
  - Debian `trixie` arşiv alanları `main contrib non-free non-free-firmware` olarak kullanılır; donanım ve Wi-Fi/GPU/ses firmware paketleri (`firmware-linux`, `firmware-linux-nonfree`, `firmware-iwlwifi`, `firmware-realtek`, `firmware-amd-graphics`, `firmware-sof-signed`) önyüklüdür.
  - Uygulama dağıtımı için `apt` + **Flatpak** (sistem düzeyinde Flathub + `gnome-software` + `gnome-software-plugin-flatpak`) kullanılır.
  - Tüm paket adları `config/package-lists/kenzora.list.chroot` içinde Debian `trixie` indeksine uygun şekilde doğrulanmış olarak tutulur.
- **Build Sistemi ve Kurulum:**
  - Manuel ISO düzenleme araçları veya Ubuntu yamalı `live-build` paketleri yerine, resmi **`debian:trixie`** Docker konteyneri içinde saf upstream **`live-build`** (`lb config` / `lb build`) ve `build.sh` kullanılır.
  - Canlı oturum `live-boot` + `live-config-systemd`, disk kurulumu ise `calamares` + `calamares-settings-debian` (`/run/live/medium/live/filesystem.squashfs` ve LightDM autologin temizliği korunarak yalnızca Kenzora 13 marka kimliği uygulanmış şekilde) ile yapılır.
- **Hedef Odak:** Saf Debian 13 + Budgie Desktop kararlılığı, düşük gecikme (gaming + yüksek çözünürlüklü 24-bit/192kHz dinamik PipeWire ses desteği) ve kutudan çıktığı gibi tam çevre birimi / WebHID / USB DAC uyumluluğu.
- **Kod Standartları:** Tüm derleme ve `chroot` kanca (hook) betikleri (`config/hooks/live/*.hook.chroot`) `set -euo pipefail` ile yazılacak, her aşama anlaşılır log üretecektir.
