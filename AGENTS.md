# Kenzora — Proje Kuralları ve Mimari Sınırlar

- **Proje Adı:** Kenzora (Sistem ID: `kenzora`)
- **Lisans:** GNU General Public License v3.0 (`GPL-3.0`)
- **Taban ve Masaüstü:** Ubuntu 26.04 LTS (`resolute`), klasik değiştirilebilir (mutable) `.deb` / `apt` mimarisi ve varsayılan masaüstü olarak **`kubuntu-desktop`**.
- **Kesin Yasaklar:** Kenzora tamamen bağımsız bir dağıtımdır. Kōon OS'ten hiçbir paket, servis, yapılandırma, `koon-*` ön ekli araç veya Fedora / Atomic / `bootc` / `rpm-ostree` mantığı bu repoya taşınmayacaktır.
- **Paket ve Sadeleştirme Politikası:**
  - `snapd` sistemde kesinlikle bulunmayacak ve `/etc/apt/preferences.d/nosnap.pref` (`Pin-Priority: -10`) ile kurulması kalıcı olarak engellenecektir.
  - Uygulama dağıtımı için `apt` + `Flatpak` (Flathub + `plasma-discover-backend-flatpak`) kullanılacaktır.
  - `kubuntu-desktop` çekirdeği ve KDE sistem araçları korunacak; aşırı paket silme (agresif debloat) yapılmayacak, yalnızca `snapd` bağımlılıkları ve gereksiz birkaç ağır varsayılan uygulama (ör. `thunderbird`) temizlenecektir.
- **Build Sistemi:** Manuel ISO düzenleme araçları (Cubic vb.) yerine tekrarlanabilir `live-build` (`lb config` / `lb build`) ve bash betikleri kullanılacaktır.
- **Hedef Odak:** Snap'siz temiz kullanıcı deneyimi, düşük gecikme (gaming + yüksek çözünürlüklü 24-bit/192kHz dinamik PipeWire ses desteği) ve kutudan çıktığı gibi tam çevre birimi / WebHID / USB DAC uyumluluğu.
- **Kod Standartları:** Tüm derleme ve `chroot` kanca (hook) betikleri `set -euo pipefail` ile yazılacak, her aşama anlaşılır log üretecektir.
