<div align="center">

# Kenzora 26.04

**Lightweight, Snap-Free & Low-Latency KDE Plasma Linux Distribution based on Ubuntu 26.04 LTS**

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-1f6feb?style=for-the-badge)](LICENSE)
[![Base: Ubuntu 26.04 LTS](https://img.shields.io/badge/Base-Ubuntu%2026.04%20LTS-E95420?style=for-the-badge)](https://ubuntu.com/)
[![Desktop: KDE Plasma](https://img.shields.io/badge/Desktop-KDE%20Plasma-1D99F3?style=for-the-badge)](https://kde.org/plasma-desktop/)

[English](#english) | [Türkçe](#türkçe)

</div>

---

## English

### Overview

**Kenzora** is an independent, clean, and performance-focused desktop Linux distribution built on **Ubuntu 26.04 LTS (`resolute`)** with the classic mutable `.deb` / `apt` architecture and **KDE Plasma** (`kubuntu-desktop`).

Designed for users who want the hardware support and stability of Ubuntu LTS without `snapd` overhead, Kenzora delivers a snap-free experience paired with **Flatpak (Flathub)**, out-of-the-box high-resolution **PipeWire** audio tuning, and low-latency gaming and peripheral defaults.

### Key Features

- **100% Snap-Free & Flatpak Ready**
  - `snapd`, `plasma-discover-backend-snap`, and Snap-dependent transitional packages (`thunderbird`) are removed and permanently blocked via `/etc/apt/preferences.d/nosnap.pref` (`Pin-Priority: -10`).
  - **Flatpak** and **Flathub** are preconfigured out of the box with full **KDE Discover** (`plasma-discover-backend-flatpak`) integration.
- **Audiophile & Low-Latency Audio**
  - **PipeWire + WirePlumber** configured for dynamic sample rate switching across **44.1 kHz – 192 kHz** with low-latency quantum defaults (`256`, range `32–2048`).
  - Dedicated **24-bit/32-bit USB DAC & IEM** WirePlumber rules (`S32LE`) with idle-suspend disabled (`session.suspend-timeout-seconds = 0`) and USB audio autosuspend turned off to eliminate pops and clicks.
  - Real-time `@audio` scheduling limits (`rtprio 95`, `memlock unlimited`, `nice -19`).
- **Gaming & Peripheral Tuning**
  - Pre-tuned `sysctl` defaults: `vm.max_map_count = 2147483642`, `vm.swappiness = 10`, `kernel.split_lock_mitigate = 0`, `net.core.default_qdisc = fq`, and `net.ipv4.tcp_congestion_control = bbr`.
  - Plug-and-play **WebHID (`hidraw` / USB)** `udev` rules for popular gaming mice, keyboards, and controllers (Wooting, Keychron, QMK/VIA, Logitech, Razer, SteelSeries, Corsair, HyperX, ATK/VXE, FGG/Madlions, Zowie, Sony DualSense, Xbox, 8BitDo, and more).
- **Live Desktop & Calamares Installer**
  - Boots directly into a clean **KDE Plasma** live desktop with a custom **Kenzora 26.04** Plymouth boot screen.
  - Includes a dark-themed **Calamares** installer supporting both **UEFI (`grub-efi`)** and **BIOS (`grub-pc`)**, which automatically removes live-only packages (`casper`, `calamares`) and installer shortcuts from the target system upon completion.

### Installation & Usage

1. **Download the ISO**
   Download `kenzora-26.04-amd64.iso` and `kenzora-26.04-amd64.iso.sha256` from the [GitHub Releases](../../releases) page and verify integrity:
   ```bash
   sha256sum -c kenzora-26.04-amd64.iso.sha256
   ```

2. **Create a Bootable USB Drive**
   Write the ISO to a USB flash drive using **Ventoy**, **Rufus**, **BalenaEtcher**, or `dd`:
   ```bash
   sudo dd if=kenzora-26.04-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
   *(Replace `/dev/sdX` with your target USB device.)*

3. **Install from the Live Session**
   Boot from the USB drive into the KDE Plasma live desktop and launch **"Install Kenzora"** from the desktop shortcut (or run `pkexec calamares`).

### Building from Source & Testing

Kenzora uses a reproducible `live-build` pipeline on Ubuntu/Debian-based hosts.

1. **Install Build Dependencies**
   ```bash
   sudo apt update
   sudo apt install -y live-build debootstrap xorriso squashfs-tools ubuntu-keyring \
     grub-pc-bin grub-efi-amd64-bin isolinux syslinux-common
   ```
   If your host's `debootstrap` does not yet include the `resolute` script:
   ```bash
   sudo ln -sf /usr/share/debootstrap/scripts/gutsy /usr/share/debootstrap/scripts/resolute
   ```

2. **Pre-flight Check & Build ISO**
   ```bash
   ./build.sh --check
   sudo ./build.sh
   ```
   The resulting image and checksum are written to `out/kenzora-26.04-amd64.iso` and `out/kenzora-26.04-amd64.iso.sha256`.

3. **Test Locally with QEMU/KVM**
   ```bash
   ./test-iso.sh
   # Or boot with UEFI (OVMF):
   ./test-iso.sh --uefi
   ```

### Repository Structure & License

```text
.
├── .github/workflows/   # Automated GitHub Actions ISO build & release pipeline
├── build.sh             # Reproducible live-build ISO build script
├── test-iso.sh          # One-command QEMU/KVM local ISO test script
├── config/
│   ├── package-lists/   # Base, network, audio, KDE Plasma, and Calamares packages
│   ├── hooks/normal/    # Chroot customization, branding, debloat, and udev hooks
│   └── includes.chroot/ # System overrides (nosnap, PipeWire, sysctl, udev, Plymouth, Calamares)
└── LICENSE              # GNU General Public License v3.0
```

Kenzora is licensed under the **GNU General Public License v3.0 (`GPL-3.0`)**. See [LICENSE](LICENSE) for full details.

---

## Türkçe

### Genel Bakış

**Kenzora**, **Ubuntu 26.04 LTS (`resolute`)** tabanlı, klasik değiştirilebilir `.deb` / `apt` mimarisini koruyan ve varsayılan masaüstü olarak **KDE Plasma** (`kubuntu-desktop`) sunan bağımsız, sade ve performans odaklı bir Linux dağıtımıdır.

Ubuntu LTS'in donanım uyumluluğu ve kararlılığını `snapd` yükü olmadan kullanmak isteyenler için tasarlanan Kenzora; **Flatpak (Flathub)** entegrasyonu, kutudan çıktığı gibi hazır yüksek çözünürlüklü **PipeWire** ses altyapısı ve düşük gecikmeli oyun/çevre birimi ayarlarıyla gelir.

### Öne Çıkan Özellikler

- **%100 Snap'siz ve Flatpak Hazır**
  - `snapd`, `plasma-discover-backend-snap` ve Snap bağımlı geçiş paketleri (`thunderbird`) sistemden arındırılmıştır ve `/etc/apt/preferences.d/nosnap.pref` (`Pin-Priority: -10`) ile kurulması kalıcı olarak engellenir.
  - **Flatpak** ve **Flathub** deposu **KDE Discover** (`plasma-discover-backend-flatpak`) ile doğrudan kullanıma hazır gelir.
- **Odyofil ve Düşük Gecikmeli Ses Altyapısı**
  - **PipeWire + WirePlumber**, **44.1 kHz – 192 kHz** dinamik örnekleme oranı geçişi ve düşük gecikmeli quantum değerleriyle (`256`, aralık `32–2048`) yapılandırılmıştır.
  - Harici **24-bit/32-bit USB DAC ve IEM** cihazları için özel WirePlumber kuralları (`S32LE`), boşta uyku tık/patlama seslerini önleyen `session.suspend-timeout-seconds = 0` ayarı ve USB ses autosuspend engeli önyüklüdür.
  - `@audio` grubu için gerçek zamanlı öncelik limitleri (`rtprio 95`, `memlock unlimited`, `nice -19`).
- **Oyun ve Çevre Birimi İyileştirmeleri**
  - Hazır `sysctl` iyileştirmeleri: `vm.max_map_count = 2147483642`, `vm.swappiness = 10`, `kernel.split_lock_mitigate = 0`, `net.core.default_qdisc = fq` ve `net.ipv4.tcp_congestion_control = bbr`.
  - Yaygın oyuncu fare, klavye ve kontrolcüleri (Wooting, Keychron, QMK/VIA, Logitech, Razer, SteelSeries, Corsair, HyperX, ATK/VXE, FGG/Madlions, Zowie, Sony DualSense, Xbox, 8BitDo vb.) için tak-çalıştır **WebHID (`hidraw` / USB)** `udev` kuralları.
- **Canlı Masaüstü ve Calamares Kurulum Aracı**
  - Özel **Kenzora 26.04** Plymouth açılış ekranıyla doğrudan **KDE Plasma** canlı oturumuna açılır.
  - Hem **UEFI (`grub-efi`)** hem **BIOS (`grub-pc`)** destekli koyu temalı **Calamares** kurulum aracı, kurulum sonunda hedef sistemden canlı ortama özgü paketleri (`casper`, `calamares`) ve kurulum kısayollarını otomatik olarak temizler.

### İndirme ve Kurulum

1. **ISO Dosyasını İndirin**
   [GitHub Releases](../../releases) sayfasından `kenzora-26.04-amd64.iso` ve `kenzora-26.04-amd64.iso.sha256` dosyalarını indirip bütünlüğünü doğrulayın:
   ```bash
   sha256sum -c kenzora-26.04-amd64.iso.sha256
   ```

2. **Önyüklenebilir USB Hazırlayın**
   ISO dosyasını **Ventoy**, **Rufus**, **BalenaEtcher** veya `dd` ile bir USB belleğe yazdırın:
   ```bash
   sudo dd if=kenzora-26.04-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
   *(Yukarıdaki `/dev/sdX` kısmını kendi USB aygıtınızla değiştirin.)*

3. **Canlı Oturumdan Diske Kurun**
   Bilgisayarı USB bellekten başlatın, KDE Plasma canlı masaüstündeki **"Kenzora Kur"** kısayolunu çalıştırın (veya uçbirimden `pkexec calamares` komutunu verin).

### Kaynaktan Derleme ve QEMU Testi

Kenzora, Ubuntu/Debian tabanlı sistemlerde tekrarlanabilir `live-build` altyapısıyla derlenir.

1. **Derleme Bağımlılıklarını Kurun**
   ```bash
   sudo apt update
   sudo apt install -y live-build debootstrap xorriso squashfs-tools ubuntu-keyring \
     grub-pc-bin grub-efi-amd64-bin isolinux syslinux-common
   ```
   Ana makinenizdeki `debootstrap` içinde `resolute` betiği henüz yoksa:
   ```bash
   sudo ln -sf /usr/share/debootstrap/scripts/gutsy /usr/share/debootstrap/scripts/resolute
   ```

2. **Ön Kontrol ve ISO Derleme**
   ```bash
   ./build.sh --check
   sudo ./build.sh
   ```
   Üretilen imaj ve özet dosyası `out/kenzora-26.04-amd64.iso` ve `out/kenzora-26.04-amd64.iso.sha256` konumuna kaydedilir.

3. **QEMU/KVM ile Yerel Test**
   ```bash
   ./test-iso.sh
   # Veya UEFI (OVMF) modunda başlatmak için:
   ./test-iso.sh --uefi
   ```

### Depo Yapısı ve Lisans

```text
.
├── .github/workflows/   # Otomatik GitHub Actions ISO derleme ve sürüm yayını
├── build.sh             # Tekrarlanabilir live-build ISO derleme betiği
├── test-iso.sh          # Tek komutla QEMU/KVM yerel ISO test betiği
├── config/
│   ├── package-lists/   # Temel sistem, ağ, ses, KDE Plasma ve Calamares paketleri
│   ├── hooks/normal/    # Chroot özelleştirme, marka kimliği, sadeleştirme ve udev kancaları
│   └── includes.chroot/ # Sistem yapılandırmaları (nosnap, PipeWire, sysctl, udev, Plymouth, Calamares)
└── LICENSE              # GNU General Public License v3.0
```

Kenzora, **GNU General Public License v3.0 (`GPL-3.0`)** ile lisanslanmıştır. Ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.
