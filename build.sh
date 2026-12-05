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
DISTRO_VERSION="26.04"
UBUNTU_CODENAME="resolute"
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
    local required_cmds=(lb debootstrap xorriso mksquashfs)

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
        log_error "  sudo apt update && sudo apt install -y live-build debootstrap xorriso squashfs-tools ubuntu-keyring grub-pc-bin grub-efi-amd64-bin isolinux syslinux syslinux-common syslinux-utils mtools dosfstools"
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
        --binary-images iso-hybrid \
        --initramfs casper \
        --iso-application "${DISTRO_NAME} Linux ${DISTRO_VERSION}" \
        --iso-volume "KENZORA_2604" \
        --linux-flavours generic \
        --apt-recommends true \
        --debian-installer false \
        --firmware-binary false \
        --firmware-chroot false \
        --memtest none \
        --checksums sha256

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

collect_artifacts() {
    log_info "Üretilen ISO dosyası toplanıyor..."
    cd "$BUILD_DIR"

    local built_iso=""
    built_iso="$(find "$BUILD_DIR" -maxdepth 1 -type f -name '*.hybrid.iso' | sort | head -n 1 || true)"
    if [[ -z "$built_iso" ]]; then
        built_iso="$(find "$BUILD_DIR" -maxdepth 1 -type f -name '*.iso' | sort | head -n 1 || true)"
    fi

    if [[ -z "$built_iso" || ! -f "$built_iso" ]]; then
        log_error "Derleme sonunda .hybrid.iso veya .iso çıktısı bulunamadı!"
        ls -la "$BUILD_DIR" >&2 || true
        exit 1
    fi

    log_info "Bulunan ISO kaynağı: ${built_iso}"
    mv -f "$built_iso" "$ISO_OUTPUT"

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
    collect_artifacts

    log_info "=== Derleme başarıyla tamamlandı ==="
}

main "$@"
