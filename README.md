# Kenzora

**Kenzora**, Ubuntu 26.04 LTS (`resolute`) tabanlı, klasik `.deb` / `apt` mimarisini koruyan, tamamen bağımsız, Snap içermeyen, düşük gecikmeli ses (24-bit / 44.1kHz–192kHz dinamik PipeWire) ve kutudan çıktığı gibi oyuncu çevre birimi / USB DAC uyumluluğuna odaklanan bir Linux dağıtımıdır.

## Özellikler (Faz 1 + Faz 2 + Faz 3)

- Tekrarlanabilir `live-build` (`lb clean` / `lb config` / `lb build`, `casper` canlı ortamı) altyapısı (`build.sh`)
- Varsayılan masaüstü olarak **`kubuntu-desktop`** (KDE Plasma + `sddm`) ve **`plasma-discover-backend-flatpak`**
- `snapd`, `thunderbird` ve `plasma-discover-backend-snap` paketlerinin `/etc/apt/preferences.d/nosnap.pref` (`Pin-Priority: -10`) ile kalıcı engellenmesi ve temizlenmesi
- `flatpak` + Flathub deposunun Discover üzerinden kutudan çıktığı gibi kullanılabilir olması
- PipeWire + WirePlumber düşük gecikme ve 44.1kHz–192kHz dinamik örnekleme yapılandırması
- Oyun/ağ `sysctl` iyileştirmeleri ve WebHID (Wooting, Keychron, Logitech, Razer, ATK/VXE, FGG/Madlions vb.) / USB DAC `udev` kuralları
- Sistem genelinde **Kenzora 26.04** marka kimliği (`os-release`, `lsb-release`, `issue`, GRUB menü başlığı ve özel Plymouth açılış teması)
- **Calamares** grafik disk kurulum aracı (UEFI + BIOS GRUB, Kenzora koyu marka teması, kurulum sonrası canlı paket/kısayol temizliği)
- **GitHub Actions** otomatik ISO derleme, Artifact ve `v*` sürüm etiketiyle otomatik GitHub Release yayını
- Tek komutla QEMU/KVM yerel ISO testi (`test-iso.sh`)

## Ana Makine Gereksinimleri

Debian / Ubuntu tabanlı bir sistemde derleme öncesi şu paketlerin kurulu olması gerekir:

```bash
sudo apt update
sudo apt install -y live-build debootstrap xorriso squashfs-tools ubuntu-archive-keyring
```

Debian tabanlı bir ana makinede `debootstrap` içinde `resolute` betiği yoksa:

```bash
sudo ln -sf /usr/share/debootstrap/scripts/gutsy /usr/share/debootstrap/scripts/resolute
```

## Kullanım

1. **Derleme öncesi ortam kontrolü:**
   ```bash
   ./build.sh --check
   ```

2. **ISO derleme:**
   ```bash
   sudo ./build.sh
   ```
   Çıktı: `out/kenzora-26.04-amd64.iso` ve `out/kenzora-26.04-amd64.iso.sha256`

3. **QEMU/KVM ile yerel test:**
   ```bash
   ./test-iso.sh
   # veya UEFI (OVMF) ile:
   ./test-iso.sh --uefi
   ```

4. **Canlı Oturumdan Diske Kurulum (Calamares):**
   Canlı ISO açıldığında masaüstündeki **"Kenzora Kur (Install Kenzora)"** kısayolundan (veya `pkexec calamares`) disk kurulumunu başlatabilirsiniz. Kurulum tamamlandığında `casper`, `calamares` ve kurulum kısayolu hedef sistemden otomatik olarak temizlenir.

## GitHub Actions ile Otomatik ISO Üretimi

[`.github/workflows/build-iso.yml`](.github/workflows/build-iso.yml) boru hattı iki şekilde çalışır:

- **Manuel Tetikleme (`workflow_dispatch`):** GitHub Actions sekmesinden elle çalıştırıldığında üretilen `kenzora-26.04-amd64.iso` ve `.sha256` dosyalarını Artifact olarak saklar (7 gün).
- **Sürüm Yayını (`v*` etiketi):** Örneğin `git tag v26.04.0 && git push origin v26.04.0` komutuyla etiket gönderildiğinde ISO ve SHA-256 dosyalarını otomatik olarak yeni bir GitHub Release içine yükler.

## Lisans

Bu proje **GNU General Public License v3.0 (`GPL-3.0`)** ile lisanslanmıştır. Ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.
