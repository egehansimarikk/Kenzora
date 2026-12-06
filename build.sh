#!/usr/bin/env bash
set -euo pipefail

# Kenzora — Ubuntu live-build 3.x Tekrarlanabilir ISO Derleme Betiği
# Lisans: GPL-3.0

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${SCRIPT_DIR}/build"
CONFIG_SRC="${SCRIPT_DIR}/config"
OUT_DIR="${SCRIPT_DIR}/out"

DISTRO_NAME="Kenzora"
DISTRO_ID="kenzora"
DISTRO_VERSION="24.04"
UBUNTU_CODENAME="noble"
ARCH="amd64"
ISO_FILENAME="${DISTRO_ID}-${DISTRO_VERSION}-${ARCH}.iso"
ISO_OUTPUT="${OUT_DIR}/${ISO_FILENAME}"

MIRROR_MAIN="http://archive.ubuntu.com/ubuntu/"
MIRROR_SECURITY="http://security.ubuntu.com/ubuntu/"

CHECK_ONLY=false

timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

log_info() {
    printf '[%s] [INFO]  %s\n' "$(timestamp)" "$*"
}

log_warn() {
    printf '[%s] [WARN]  %s\n' "$(timestamp)" "$*" >&2
}

log_error() {
    printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2
}

usage() {
    cat <<EOF
Kullanım: $0 [SEÇENEKLER]

Seçenekler:
  --check    Yalnızca bağımlılık ve yapılandırma ön-kontrolünü çalıştırır (root gerekmez)
  -h, --help Bu yardım mesajını gösterir

Örnekler:
  ./build.sh --check
  sudo ./build.sh
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --check)
                CHECK_ONLY=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                log_error "Bilinmeyen parametre: $1"
                usage
                exit 1
                ;;
        esac
    done
}

check_dependencies() {
    local missing=0
    local required_cmds=(lb debootstrap xorriso mksquashfs grub-mkrescue mformat)

    log_info "Derleme ortamı bağımlılıkları kontrol ediliyor..."

    for cmd in "${required_cmds[@]}"; do
        if command -v "$cmd" >/dev/null 2>&1; then
            log_info "  [OK]    $cmd -> $(command -v "$cmd")"
        else
            log_error "  [EKSİK] $cmd bulunamadı."
            missing=1
        fi
    done

    if [[ -f /usr/share/keyrings/ubuntu-archive-keyring.gpg ]]; then
        log_info "  [OK]    ubuntu-archive-keyring.gpg mevcut"
    else
        log_error "  [EKSİK] /usr/share/keyrings/ubuntu-archive-keyring.gpg bulunamadı (paket: ubuntu-keyring)."
        missing=1
    fi

    if [[ -e "/usr/share/debootstrap/scripts/${UBUNTU_CODENAME}" ]]; then
        log_info "  [OK]    debootstrap betiği (${UBUNTU_CODENAME}) mevcut"
    else
        log_error "  [EKSİK] /usr/share/debootstrap/scripts/${UBUNTU_CODENAME} bulunamadı."
        log_warn  "          Çözüm: sudo ln -sf /usr/share/debootstrap/scripts/gutsy /usr/share/debootstrap/scripts/${UBUNTU_CODENAME}"
        missing=1
    fi

    if [[ ! -d "$CONFIG_SRC" ]]; then
        log_error "  [EKSİK] Yapılandırma dizini bulunamadı: $CONFIG_SRC"
        missing=1
    else
        log_info "  [OK]    Yapılandırma dizini mevcut: $CONFIG_SRC"
    fi

    if [[ "$missing" -ne 0 ]]; then
        log_error "Eksik bağımlılıklar tespit edildi. Kurulum için:"
        log_error "  sudo apt update && sudo apt install -y live-build debootstrap xorriso squashfs-tools ubuntu-keyring grub-common grub-pc-bin grub-efi-amd64-bin mtools dosfstools"
        return 1
    fi

    log_info "Tüm ortam bağımlılıkları hazır."
    return 0
}

prepare_build_dir() {
    log_info "İzole derleme çalışma alanı hazırlanıyor: ${BUILD_DIR}"
    mkdir -p "$BUILD_DIR" "$OUT_DIR"

    cd "$BUILD_DIR"

    if [[ -d "${BUILD_DIR}/config" || -d "${BUILD_DIR}/.build" ]]; then
        log_info "Önceki derleme artıkları temizleniyor (lb clean --purge)..."
        lb clean --purge
    fi
}

configure_live_build() {
    log_info "live-build 3.x yapılandırılıyor (Ubuntu ${DISTRO_VERSION} ${UBUNTU_CODENAME} / ${ARCH})..."
    cd "$BUILD_DIR"

    lb config \
        --mode ubuntu \
        --distribution "$UBUNTU_CODENAME" \
        --parent-distribution "$UBUNTU_CODENAME" \
        --architectures "$ARCH" \
        --archive-areas "main restricted universe multiverse" \
        --parent-archive-areas "main restricted universe multiverse" \
        --mirror-bootstrap "$MIRROR_MAIN" \
        --mirror-chroot "$MIRROR_MAIN" \
        --mirror-chroot-security "$MIRROR_SECURITY" \
        --mirror-binary "$MIRROR_MAIN" \
        --mirror-binary-security "$MIRROR_SECURITY" \
        --binary-images none \
        --bootloader none \
        --initramfs casper \
        --linux-flavours generic \
        --apt-recommends true \
        --debian-installer false \
        --firmware-binary false \
        --firmware-chroot false \
        --memtest none \
        --checksums none

    log_info "Kenzora yapılandırmaları (${CONFIG_SRC}) derleme alanına kopyalanıyor..."
    cp -a "${CONFIG_SRC}/." "${BUILD_DIR}/config/"

    if [[ -d "${BUILD_DIR}/config/hooks/normal" ]]; then
        chmod +x "${BUILD_DIR}/config/hooks/normal/"*.hook.chroot
    fi
}

run_live_build() {
    log_info "ISO derlemesi başlatılıyor (lb build)..."
    cd "$BUILD_DIR"
    lb build
}

build_hybrid_iso() {
    log_info "BIOS + UEFI hibrit ISO oluşturuluyor (grub-mkrescue / xorriso)..."
    local binary_dir="${BUILD_DIR}/binary"
    local casper_dir="${binary_dir}/casper"

    if [[ ! -f "${casper_dir}/filesystem.squashfs" ]]; then
        log_error "SquashFS kök dosya sistemi bulunamadı: ${casper_dir}/filesystem.squashfs"
        ls -la "$binary_dir" "$casper_dir" >&2 || true
        exit 1
    fi

    local kernel_path=""
    local initrd_path=""
    kernel_path="$(find "$casper_dir" -maxdepth 1 -type f -name 'vmlinuz-*' | sort -V | tail -n 1 || true)"
    initrd_path="$(find "$casper_dir" -maxdepth 1 -type f -name 'initrd.img-*' | sort -V | tail -n 1 || true)"

    if [[ -z "$kernel_path" || -z "$initrd_path" ]]; then
        log_error "Casper dizininde çekirdek (vmlinuz-*) veya initrd (initrd.img-*) bulunamadı!"
        ls -la "$casper_dir" >&2 || true
        exit 1
    fi

    local kernel_name
    local initrd_name
    kernel_name="$(basename "$kernel_path")"
    initrd_name="$(basename "$initrd_path")"
    log_info "Kullanılan çekirdek: /casper/${kernel_name}"
    log_info "Kullanılan initrd:   /casper/${initrd_name}"

    mkdir -p "${binary_dir}/.disk" "${binary_dir}/boot/grub"
    printf '%s %s (%s) - %s\n' "$DISTRO_NAME" "$DISTRO_VERSION" "$UBUNTU_CODENAME" "$ARCH" > "${binary_dir}/.disk/info"
    touch "${binary_dir}/.disk/base_installable"
    printf 'full_cd/single\n' > "${binary_dir}/.disk/cd_type"

    cat > "${binary_dir}/boot/grub/grub.cfg" <<EOF
set default="0"
set timeout=5

if loadfont unicode ; then
  set gfxmode=auto
  insmod all_video
  insmod gfxterm
  terminal_output gfxterm
fi

set menu_color_normal=white/black
set menu_color_highlight=black/light-gray

menuentry "Try or Install ${DISTRO_NAME} ${DISTRO_VERSION} LTS" {
    set gfxpayload=keep
    linux /casper/${kernel_name} boot=casper quiet splash ---
    initrd /casper/${initrd_name}
}

menuentry "${DISTRO_NAME} ${DISTRO_VERSION} LTS (Safe Graphics)" {
    set gfxpayload=keep
    linux /casper/${kernel_name} boot=casper nomodeset ---
    initrd /casper/${initrd_name}
}

if [ "\${grub_platform}" = "efi" ]; then
    menuentry "UEFI Firmware Settings" {
        fwsetup
    }
fi
EOF

    rm -f "$ISO_OUTPUT"
    grub-mkrescue \
        -o "$ISO_OUTPUT" \
        "$binary_dir" \
        -- \
        -volid "KENZORA_2404" \
        -application_id "${DISTRO_NAME} Linux ${DISTRO_VERSION} LTS"

    if [[ ! -f "$ISO_OUTPUT" ]]; then
        log_error "grub-mkrescue ISO çıktısını oluşturamadı: ${ISO_OUTPUT}"
        exit 1
    fi

    (
        cd "$OUT_DIR"
        sha256sum "$ISO_FILENAME" > "${ISO_FILENAME}.sha256"
    )

    log_info "ISO başarıyla oluşturuldu: ${ISO_OUTPUT}"
    log_info "SHA-256 özeti kaydedildi: ${ISO_OUTPUT}.sha256"
    ls -lh "$ISO_OUTPUT" "${ISO_OUTPUT}.sha256"
}

main() {
    parse_args "$@"

    log_info "=== ${DISTRO_NAME} ${DISTRO_VERSION} (${UBUNTU_CODENAME}) ISO Derleme Süreci ==="

    check_dependencies

    if [[ "$CHECK_ONLY" == true ]]; then
        log_info "--check modu tamamlandı, derleme başlatılmadı."
        exit 0
    fi

    if [[ "${EUID}" -ne 0 ]]; then
        log_error "ISO derlemek için root yetkisi gereklidir. Lütfen 'sudo ./build.sh' şeklinde çalıştırın."
        exit 1
    fi

    prepare_build_dir
    configure_live_build
    run_live_build
    build_hybrid_iso

    log_info "=== Derleme başarıyla tamamlandı ==="
}

main "$@"
