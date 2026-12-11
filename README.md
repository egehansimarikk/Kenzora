<div align="center">

# Kenzora 13 (Trixie)

**Clean, Modern & Low-Latency Budgie Linux Distribution based on Debian 13 (`trixie`)**

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-1f6feb?style=for-the-badge)](LICENSE)
[![Base: Debian 13 (trixie)](https://img.shields.io/badge/Base-Debian%2013%20(trixie)-A81D33?style=for-the-badge)](https://www.debian.org/)
[![Desktop: Budgie](https://img.shields.io/badge/Desktop-Budgie-5294E2?style=for-the-badge)](https://buddiesofbudgie.org/)

[English](#english) | [Türkçe](#türkçe)

</div>

---

## English

### Overview

**Kenzora** is an independent, clean, and performance-focused desktop Linux distribution built on **Debian 13 (`trixie`)** with the classic mutable `.deb` / `apt` architecture and the **Budgie Desktop** (`budgie-desktop`, `budgie-desktop-environment`) paired with **LightDM + Slick Greeter**.

Built directly from upstream Debian archives (`main contrib non-free non-free-firmware`) using official **`live-build`** inside a pure **`debian:trixie`** container, Kenzora delivers hardware-ready firmware out of the box, full Kenzora 13 dark visual branding (`Arc-Dark`, `Papirus-Dark`, `Bibata-Modern-Classic`, `Inter`, `JetBrains Mono`), preconfigured **Flatpak (Flathub)** via **GNOME Software**, high-resolution **PipeWire** audio tuning, and low-latency gaming and peripheral defaults.

### Key Features

- **Pure Debian 13 (`trixie`) + Budgie Desktop**
  - Built cleanly with upstream Debian **`live-build`** (`lb config` / `lb build`), `live-boot`, and `live-config-systemd`.
  - Ships with **Budgie Desktop**, **Nautilus**, **GNOME Terminal**, **LightDM + Slick Greeter**, **Arc-Dark**, **Papirus-Dark**, **Bibata-Modern-Classic**, **Inter & JetBrains Mono** fonts, **fastfetch**, **Firefox ESR**, **VLC**, **LibreOffice**, **GParted**, **Timeshift**, and **UFW / GUFW**.
  - **Flatpak** and system-wide **Flathub** are preconfigured out of the box with **GNOME Software** (`gnome-software-plugin-flatpak`).
- **Out-of-the-Box Hardware & Firmware Support**
  - Includes `linux-image-amd64`, `firmware-linux`, `firmware-linux-free`, `firmware-linux-nonfree`, `firmware-iwlwifi`, `firmware-realtek`, `firmware-amd-graphics`, `firmware-sof-signed`, and `mesa-vulkan-drivers`.
- **Audiophile & Low-Latency Audio**
  - **PipeWire + WirePlumber** (`pipewire-audio`, `wireplumber`, `pipewire-alsa`, `pipewire-pulse`, `pipewire-jack`) configured for dynamic sample rate switching across **44.1 kHz – 192 kHz** with low-latency quantum defaults (`256`, range `32–2048`).
  - Dedicated **24-bit/32-bit USB DAC & IEM** WirePlumber rules (`S32LE`) with idle-suspend disabled (`session.suspend-timeout-seconds = 0`) and USB audio autosuspend turned off to eliminate pops and clicks.
  - Real-time `@audio` scheduling limits (`rtprio 95`, `memlock unlimited`, `nice -19`).
- **Gaming & Peripheral Tuning**
  - Pre-tuned `sysctl` defaults: `vm.max_map_count = 2147483642`, `vm.swappiness = 10`, `kernel.split_lock_mitigate = 0`, `net.core.default_qdisc = fq`, and `net.ipv4.tcp_congestion_control = bbr`.
  - Plug-and-play **WebHID (`hidraw` / USB)** `udev` rules for popular gaming mice, keyboards, and controllers (Wooting, Keychron, QMK/VIA, Logitech, Razer, SteelSeries, Corsair, HyperX, ATK/VXE, FGG/Madlions, Zowie, Sony DualSense, Xbox, 8BitDo, and more).
- **Live Desktop & Calamares Installer**
  - Boots directly into a clean **Budgie** live desktop with a custom **Kenzora 13** Plymouth boot screen, dark wallpaper/theme defaults, and a trusted desktop installer launcher.
  - Powered by **Calamares** (`calamares-settings-debian`) with **Kenzora 13** branding, supporting both **UEFI (`grub-efi`)** and **BIOS (`grub-pc`)**, `/run/live/medium/live/filesystem.squashfs`, and clean LightDM autologin handling on the installed system.

### Installation & Usage

1. **Download the ISO**
   Download `kenzora-13-budgie-amd64.iso` and `kenzora-13-budgie-amd64.iso.sha256` from the [GitHub Releases](../../releases) page and verify integrity:
   ```bash
   sha256sum -c kenzora-13-budgie-amd64.iso.sha256
   ```

2. **Create a Bootable USB Drive**
   Write the ISO to a USB flash drive using **Ventoy**, **Rufus**, **BalenaEtcher**, or `dd`:
   ```bash
   sudo dd if=kenzora-13-budgie-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
   *(Replace `/dev/sdX` with your target USB device.)*

3. **Install from the Live Session**
   Boot from the USB drive into the Budgie live desktop and launch **"Install Kenzora"** from the desktop shortcut.

### Building from Source & Testing

Kenzora uses upstream Debian **`live-build`** inside an official **`debian:trixie`** container for reproducible zero-patch ISO builds.

1. **Build ISO using Docker (`debian:trixie`)**
   ```bash
   docker run --rm --privileged -v "$PWD:/build" -w /build debian:trixie bash -c '
     apt-get update && apt-get install -y --no-install-recommends \
       live-build debootstrap xorriso squashfs-tools \
       grub-pc-bin grub-efi-amd64-bin dosfstools mtools ca-certificates
     ./build.sh --check
     ./build.sh
   '
   ```
   *(Or run `./build.sh --check && sudo ./build.sh` directly on a Debian 13 `trixie` host.)*
   The resulting image and checksum are written to `out/kenzora-13-budgie-amd64.iso` and `out/kenzora-13-budgie-amd64.iso.sha256`.

2. **Test Locally with QEMU/KVM**
   ```bash
   ./test-iso.sh
   # Or boot with UEFI (OVMF):
   ./test-iso.sh --uefi
   ```

### Official APT Repository & `kenzora-system` Updates

Kenzora 13 ships a single-source-of-truth meta-package (`kenzora-system` in `packages/kenzora-system/`) synced from `config/includes.chroot/` via `scripts/sync-kenzora-pkg.sh` and automatically built/published to GitHub Pages (`gh-pages`) by `.github/workflows/publish-apt.yml`.

1. **One-Time GPG Key Setup**
   Generate a dedicated repository signing key (select RSA/RSA or ECC Sign-only, no expiration or long expiration):
   ```bash
   gpg --full-generate-key
   gpg --list-secret-keys --keyid-format=long
   ```
   Export the ASCII-armored private key (to store in GitHub Secrets) and the binary public keyring (to bundle in the ISO):
   ```bash
   gpg --armor --export-secret-keys <KEY_ID>
   mkdir -p config/includes.chroot/usr/share/keyrings
   gpg --export <KEY_ID> > config/includes.chroot/usr/share/keyrings/kenzora-archive-keyring.gpg
   ```

2. **Configure GitHub Secrets & GitHub Pages**
   - In GitHub repository **Settings → Secrets and variables → Actions**, add:
     - `GPG_PRIVATE_KEY`: full output of `gpg --armor --export-secret-keys <KEY_ID>`
     - `GPG_PASSPHRASE` *(optional)*: passphrase if the key is protected by one
   - In GitHub repository **Settings → Pages**, set **Source** to **Deploy from a branch** → branch `gh-pages` / `/ (root)`.
   - Commit `config/includes.chroot/usr/share/keyrings/kenzora-archive-keyring.gpg` (if bundled) and trigger **Publish Kenzora APT Repository** (`publish-apt.yml`). During ISO builds, `070-kenzora-apt-repo.hook.chroot` automatically activates `/etc/apt/sources.list.d/kenzora.list` only when a valid keyring is available, keeping `apt update` safe otherwise.

3. **Release Updates to Installed Systems**
   ```bash
   # 1. Edit canonical files under config/includes.chroot/
   # 2. Sync them into packages/kenzora-system/
   ./scripts/sync-kenzora-pkg.sh
   # 3. Bump Version in packages/kenzora-system/DEBIAN/control (e.g., 13.0.1 -> 13.0.2)
   git add config/includes.chroot packages/kenzora-system
   git commit -m "chore(kenzora-system): bump version to 13.0.2"
   git push origin main
   ```
   GitHub Actions builds the signed `.deb` and updates `gh-pages`; installed Kenzora 13 systems receive the update via:
   ```bash
   sudo apt update && sudo apt upgrade
   ```

### Repository Structure & License

```text
.
├── .github/workflows/   # Automated ISO build & signed APT repository (debian:trixie container)
├── build.sh             # Reproducible upstream Debian live-build ISO script
├── test-iso.sh          # One-command QEMU/KVM local ISO test script
├── scripts/
│   └── sync-kenzora-pkg.sh  # Syncs canonical config/includes.chroot assets into kenzora-system
├── packages/
│   └── kenzora-system/  # Debian Policy-compliant kenzora-system meta-package
├── config/
│   ├── package-lists/   # Verified Debian trixie Budgie, firmware, audio, and Calamares packages
│   ├── hooks/live/      # Live chroot hooks (Flathub, audio/gaming, udev, branding, Calamares, APT repo)
│   └── includes.chroot/ # System configs (LightDM/Slick Greeter, dconf, skel, live-config, PipeWire, sysctl, udev, Plymouth, Calamares, APT)
└── LICENSE              # GNU General Public License v3.0
```

Kenzora is licensed under the **GNU General Public License v3.0 (`GPL-3.0`)**. See [LICENSE](LICENSE) for full details.

---

## Türkçe

### Genel Bakış

**Kenzora**, **Debian 13 (`trixie`)** tabanlı, klasik değiştirilebilir `.deb` / `apt` mimarisini koruyan ve varsayılan masaüstü olarak **Budgie Desktop** (`budgie-desktop`, `budgie-desktop-environment`) ile **LightDM + Slick Greeter** sunan bağımsız, sade ve performans odaklı bir Linux dağıtımıdır.

Resmi **`debian:trixie`** konteyneri içinde sıfır yamayla çalışan saf Debian **`live-build`** altyapısıyla derlenen Kenzora; `main contrib non-free non-free-firmware` arşivlerinden gelen tam donanım/firmware desteği, Kenzora 13 koyu görsel kimliği (`Arc-Dark`, `Papirus-Dark`, `Bibata-Modern-Classic`, `Inter`, `JetBrains Mono`), **GNOME Software + Flathub** entegrasyonu, yüksek çözünürlüklü **PipeWire** ses altyapısı ve düşük gecikmeli oyun/çevre birimi ayarlarıyla gelir.

### Öne Çıkan Özellikler

- **Saf Debian 13 (`trixie`) + Budgie Masaüstü**
  - Upstream Debian **`live-build`** (`lb config` / `lb build`), `live-boot` ve `live-config-systemd` ile tekrarlanabilir şekilde üretilir.
  - **Budgie Desktop**, **Nautilus**, **GNOME Terminal**, **LightDM + Slick Greeter**, **Arc-Dark**, **Papirus-Dark**, **Bibata-Modern-Classic**, **Inter & JetBrains Mono** yazı tipleri, **fastfetch**, **Firefox ESR**, **VLC**, **LibreOffice**, **GParted**, **Timeshift** ve **UFW / GUFW** önyüklüdür.
  - **Flatpak** ve sistem düzeyinde **Flathub** deposu **GNOME Software** (`gnome-software-plugin-flatpak`) ile doğrudan kullanıma hazır gelir.
- **Kutudan Çıktığı Gibi Donanım ve Firmware Desteği**
  - `linux-image-amd64`, `firmware-linux`, `firmware-linux-free`, `firmware-linux-nonfree`, `firmware-iwlwifi`, `firmware-realtek`, `firmware-amd-graphics`, `firmware-sof-signed` ve `mesa-vulkan-drivers` paketlerini içerir.
- **Odyofil ve Düşük Gecikmeli Ses Altyapısı**
  - **PipeWire + WirePlumber**, **44.1 kHz – 192 kHz** dinamik örnekleme oranı geçişi ve düşük gecikmeli quantum değerleriyle (`256`, aralık `32–2048`) yapılandırılmıştır.
  - Harici **24-bit/32-bit USB DAC ve IEM** cihazları için özel WirePlumber kuralları (`S32LE`), boşta uyku tık/patlama seslerini önleyen `session.suspend-timeout-seconds = 0` ayarı ve USB ses autosuspend engeli önyüklüdür.
  - `@audio` grubu için gerçek zamanlı öncelik limitleri (`rtprio 95`, `memlock unlimited`, `nice -19`).
- **Oyun ve Çevre Birimi İyileştirmeleri**
  - Hazır `sysctl` iyileştirmeleri: `vm.max_map_count = 2147483642`, `vm.swappiness = 10`, `kernel.split_lock_mitigate = 0`, `net.core.default_qdisc = fq` ve `net.ipv4.tcp_congestion_control = bbr`.
  - Yaygın oyuncu fare, klavye ve kontrolcüleri (Wooting, Keychron, QMK/VIA, Logitech, Razer, SteelSeries, Corsair, HyperX, ATK/VXE, FGG/Madlions, Zowie, Sony DualSense, Xbox, 8BitDo vb.) için tak-çalıştır **WebHID (`hidraw` / USB)** `udev` kuralları.
- **Canlı Masaüstü ve Calamares Kurulum Aracı**
  - Özel **Kenzora 13** Plymouth açılış ekranı, koyu tema/duvar kağıdı varsayılanları ve güvenilir (`chmod +x` + GIO trusted) masaüstü kurulum kısayoluyla doğrudan **Budgie** canlı oturumuna açılır.
  - `calamares-settings-debian` varsayılanlarını (`/run/live/medium/live/filesystem.squashfs` ve LightDM autologin temizliği) **Kenzora 13** marka kimliğiyle korur; hem **UEFI (`grub-efi`)** hem **BIOS (`grub-pc`)** kurulumunu destekler.

### İndirme ve Kurulum

1. **ISO Dosyasını İndirin**
   [GitHub Releases](../../releases) sayfasından `kenzora-13-budgie-amd64.iso` ve `kenzora-13-budgie-amd64.iso.sha256` dosyalarını indirip bütünlüğünü doğrulayın:
   ```bash
   sha256sum -c kenzora-13-budgie-amd64.iso.sha256
   ```

2. **Önyüklenebilir USB Hazırlayın**
   ISO dosyasını **Ventoy**, **Rufus**, **BalenaEtcher** veya `dd` ile bir USB belleğe yazdırın:
   ```bash
   sudo dd if=kenzora-13-budgie-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
   *(Yukarıdaki `/dev/sdX` kısmını kendi USB aygıtınızla değiştirin.)*

3. **Canlı Oturumdan Diske Kurun**
   Bilgisayarı USB bellekten başlatın ve Budgie canlı masaüstündeki **"Kenzora Kur"** kısayolunu çalıştırın.

### Kaynaktan Derleme ve QEMU Testi

Kenzora, resmi **`debian:trixie`** konteyneri içinde sıfır yamayla çalışan upstream Debian **`live-build`** altyapısıyla derlenir.

1. **Docker (`debian:trixie`) ile ISO Derleme**
   ```bash
   docker run --rm --privileged -v "$PWD:/build" -w /build debian:trixie bash -c '
     apt-get update && apt-get install -y --no-install-recommends \
       live-build debootstrap xorriso squashfs-tools \
       grub-pc-bin grub-efi-amd64-bin dosfstools mtools ca-certificates
     ./build.sh --check
     ./build.sh
   '
   ```
   *(Alternatif olarak doğrudan Debian 13 `trixie` sistemde `./build.sh --check && sudo ./build.sh` çalıştırılabilir.)*
   Üretilen imaj ve özet dosyası `out/kenzora-13-budgie-amd64.iso` ve `out/kenzora-13-budgie-amd64.iso.sha256` konumuna kaydedilir.

2. **QEMU/KVM ile Yerel Test**
   ```bash
   ./test-iso.sh
   # Veya UEFI (OVMF) modunda başlatmak için:
   ./test-iso.sh --uefi
   ```

### Resmi APT Deposu ve `kenzora-system` Güncelleme Akışı

Kenzora 13, `config/includes.chroot/` altındaki kanonik yapılandırmalardan `scripts/sync-kenzora-pkg.sh` ile senkronize edilen tek kaynaklı `kenzora-system` meta paketini (`packages/kenzora-system/`) kullanır ve `.github/workflows/publish-apt.yml` iş akışıyla imzalı olarak GitHub Pages (`gh-pages`) üzerinden yayınlar.

1. **Tek Seferlik GPG Anahtarı Üretme**
   Depo imzalama için bir GPG anahtarı oluşturun ve uzun anahtar kimliğini (Key ID) listeleyin:
   ```bash
   gpg --full-generate-key
   gpg --list-secret-keys --keyid-format=long
   ```
   GitHub Secrets için ASCII-armored gizli anahtarı ve ISO içine gömmek üzere ikili (binary) açık anahtar halkasını dışa aktarın:
   ```bash
   gpg --armor --export-secret-keys <KEY_ID>
   mkdir -p config/includes.chroot/usr/share/keyrings
   gpg --export <KEY_ID> > config/includes.chroot/usr/share/keyrings/kenzora-archive-keyring.gpg
   ```

2. **GitHub Secrets ve GitHub Pages Aktivasyonu**
   - GitHub deposunda **Settings → Secrets and variables → Actions** altına şu gizli değişkenleri ekleyin:
     - `GPG_PRIVATE_KEY`: `gpg --armor --export-secret-keys <KEY_ID>` çıktısının tamamı
     - `GPG_PASSPHRASE` *(isteğe bağlı)*: Anahtar parola ile korunuyorsa parolası
   - GitHub deposunda **Settings → Pages** altında **Source** olarak **Deploy from a branch** → `gh-pages` dalı / `/ (root)` seçin.
   - `config/includes.chroot/usr/share/keyrings/kenzora-archive-keyring.gpg` dosyasını commit edip **Publish Kenzora APT Repository** (`publish-apt.yml`) iş akışını çalıştırın. ISO derlemesi sırasında `070-kenzora-apt-repo.hook.chroot` yalnızca geçerli anahtar mevcutsa `/etc/apt/sources.list.d/kenzora.list` dosyasını etkinleştirir; aksi durumda `apt update` hatasını önlemek için kaynağı devre dışı tutar.

3. **Kurulu Sistemlere Güncelleme Gönderme Akışı**
   ```bash
   # 1. Kanonik dosyaları config/includes.chroot/ altında düzenleyin
   # 2. Paket içeriğini senkronize edin
   ./scripts/sync-kenzora-pkg.sh
   # 3. packages/kenzora-system/DEBIAN/control içindeki Version değerini artırın (örn. 13.0.1 -> 13.0.2)
   git add config/includes.chroot packages/kenzora-system
   git commit -m "chore(kenzora-system): bump version to 13.0.2"
   git push origin main
   ```
   GitHub Actions yeni `.deb` paketini imzalayıp `gh-pages` dalına yayınlar; kurulu Kenzora 13 sistemleri güncellemeyi şu komutla alır:
   ```bash
   sudo apt update && sudo apt upgrade
   ```

### Depo Yapısı ve Lisans

```text
.
├── .github/workflows/   # Otomatik ISO derleme ve imzalı APT deposu yayını (debian:trixie konteyneri)
├── build.sh             # Tekrarlanabilir saf Debian live-build ISO derleme betiği
├── test-iso.sh          # Tek komutla QEMU/KVM yerel ISO test betiği
├── scripts/
│   └── sync-kenzora-pkg.sh  # Kanonik config/includes.chroot dosyalarını kenzora-system paketine senkronize eder
├── packages/
│   └── kenzora-system/  # Debian Policy uyumlu kenzora-system meta paketi
├── config/
│   ├── package-lists/   # Doğrulanmış Debian trixie Budgie, firmware, ses ve Calamares paketleri
│   ├── hooks/live/      # Canlı chroot kancaları (Flathub, ses/oyun, udev, marka kimliği, Calamares, APT deposu)
│   └── includes.chroot/ # Sistem yapılandırmaları (LightDM/Slick Greeter, dconf, skel, live-config, PipeWire, sysctl, udev, Plymouth, Calamares, APT)
└── LICENSE              # GNU General Public License v3.0
```

Kenzora, **GNU General Public License v3.0 (`GPL-3.0`)** ile lisanslanmıştır. Ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.
