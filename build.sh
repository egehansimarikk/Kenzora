#!/usr/bin/env bash
set -euo pipefail

# Kenzora 13 (Debian Trixie + Cinnamon) — Saf live-build ISO Derleme Betiği
# Lisans: GPL-3.0

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${SCRIPT_DIR}/work"
CONFIG_SRC="${SCRIPT_DIR}/config"
OUT_DIR="${SCRIPT_DIR}/out"

DISTRO_NAME="Kenzora"
DISTRO_VERSION="13"
DEBIAN_CODENAME="trixie"
ARCH="amd64"
ISO_FILENAME="kenzora-13-cinnamon-amd64.iso"
ISO_OUTPUT="${OUT_DIR}/${ISO_FILENAME}"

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
  --check    Yalnızca live-build bağımlılıklarını ve yapılandırmayı doğrular (root gerekmez)
  -h, --help Bu yardım mesajını gösterir

Örnekler:
  ./build.sh --check
  sudo ./build.sh
  docker run --rm --privileged -v "\$PWD:/build" -w /build debian:trixie ./build.sh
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
    local required_cmds=(lb debootstrap xorriso mksquashfs sha256sum)

    log_info "Debian ${DISTRO_VERSION} (${DEBIAN_CODENAME}) live-build ortam bağımlılıkları kontrol ediliyor..."

    for cmd in "${required_cmds[@]}"; do
        if command -v "$cmd" >/dev/null 2>&1; then
            log_info "  [OK]    $cmd -> $(command -v "$cmd")"
        else
            log_error "  [EKSİK] $cmd bulunamadı."
            missing=1
        fi
    done

    if [[ ! -d "$CONFIG_SRC" ]]; then
        log_error "  [EKSİK] Yapılandırma dizini bulunamadı: $CONFIG_SRC"
        missing=1
    else
        log_info "  [OK]    Yapılandırma dizini mevcut: $CONFIG_SRC"
    fi

    if [[ ! -f "${CONFIG_SRC}/package-lists/kenzora.list.chroot" ]]; then
        log_error "  [EKSİK] Paket listesi bulunamadı: ${CONFIG_SRC}/package-lists/kenzora.list.chroot"
        missing=1
    else
        log_info "  [OK]    Paket listesi mevcut: config/package-lists/kenzora.list.chroot"
    fi

    if [[ ! -d "${CONFIG_SRC}/hooks/live" ]] || ! compgen -G "${CONFIG_SRC}/hooks/live/*.hook.chroot" >/dev/null; then
        log_error "  [EKSİK] config/hooks/live/*.hook.chroot kanca betikleri bulunamadı."
        missing=1
    else
        log_info "  [OK]    Canlı chroot kancaları mevcut: config/hooks/live/"
    fi

    if [[ ! -d "${CONFIG_SRC}/includes.chroot" ]]; then
        log_error "  [EKSİK] config/includes.chroot dizini bulunamadı."
        missing=1
    else
        log_info "  [OK]    Sistem eklentileri mevcut: config/includes.chroot/"
    fi

    if [[ "$missing" -ne 0 ]]; then
        log_error "Eksik bağımlılık veya yapılandırma tespit edildi."
        log_error "Debian trixie ortamında kurulum için:"
        log_error "  apt-get update && apt-get install -y live-build debootstrap xorriso squashfs-tools grub-pc-bin grub-efi-amd64-bin dosfstools mtools ca-certificates"
        return 1
    fi

    log_info "Tüm live-build bağımlılıkları ve yapılandırmalar hazır."
    return 0
}

cleanup_work_mounts() {
    local chroot_dir="${WORK_DIR}/chroot"
    local mnt

    for mnt in \
        "${chroot_dir}/dev/pts" \
        "${chroot_dir}/dev" \
        "${chroot_dir}/proc" \
        "${chroot_dir}/sys" \
        "${chroot_dir}/run"; do
        if mountpoint -q "$mnt" 2>/dev/null; then
            log_warn "Kalan chroot bağlaması çözülüyor: ${mnt}"
            umount -lf "$mnt" || true
        fi
    done
}

cleanup_on_exit() {
    local exit_code=$?
    if [[ "$exit_code" -ne 0 ]]; then
        log_warn "Derleme hata ile sonlandı (kod: ${exit_code}); çalışma alanı bağlamaları kontrol ediliyor..."
        cleanup_work_mounts
    fi
}

prepare_live_build_workspace() {
    log_info "Saf live-build çalışma dizini hazırlanıyor: ${WORK_DIR}"
    cleanup_work_mounts
    rm -rf "$WORK_DIR"
    mkdir -p "${WORK_DIR}/config" "$OUT_DIR"

    cp -a "${CONFIG_SRC}/package-lists" "${WORK_DIR}/config/"
    cp -a "${CONFIG_SRC}/hooks" "${WORK_DIR}/config/"
    cp -a "${CONFIG_SRC}/includes.chroot" "${WORK_DIR}/config/"
    chmod 0755 "${WORK_DIR}/config/hooks/live/"*.hook.chroot

    log_info "Yapılandırma dosyaları ${WORK_DIR}/config/ altına kopyalandı."
}

configure_live_build() {
    log_info "lb config parametreleri (${DEBIAN_CODENAME} / ${ARCH}) uygulanıyor..."
    cd "$WORK_DIR"

    lb config \
        --distribution trixie \
        --architectures amd64 \
        --archive-areas "main contrib non-free non-free-firmware" \
        --binary-images iso-hybrid \
        --bootloaders "grub-pc,grub-efi" \
        --debian-installer false \
        --iso-application "Kenzora 13 Cinnamon" \
        --iso-volume "KENZORA_13" \
        --bootappend-live "boot=live components splash quiet"

    log_info "lb config tamamlandı."
}

run_live_build() {
    log_info "lb build başlatılıyor (debootstrap -> chroot -> squashfs -> iso-hybrid)..."
    cd "$WORK_DIR"

    lb build

    local produced_iso="${WORK_DIR}/live-image-${ARCH}.hybrid.iso"
    if [[ ! -f "$produced_iso" ]]; then
        produced_iso="$(find "$WORK_DIR" -maxdepth 1 -type f -name '*.iso' | head -n 1 || true)"
    fi

    if [[ -z "$produced_iso" || ! -f "$produced_iso" ]]; then
        log_error "lb build tamamlandı ancak üretilen ISO dosyası bulunamadı!"
        ls -la "$WORK_DIR" >&2 || true
        exit 1
    fi

    rm -f "$ISO_OUTPUT" "${ISO_OUTPUT}.sha256"
    mv "$produced_iso" "$ISO_OUTPUT"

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

    log_info "=== ${DISTRO_NAME} ${DISTRO_VERSION} (Debian ${DEBIAN_CODENAME} + Cinnamon) live-build Derleme Süreci ==="

    check_dependencies

    if [[ "$CHECK_ONLY" == true ]]; then
        log_info "--check modu tamamlandı, derleme başlatılmadı."
        exit 0
    fi

    if [[ "${EUID}" -ne 0 ]]; then
        log_error "ISO derlemek için root yetkisi gereklidir. Lütfen root veya 'sudo ./build.sh' olarak çalıştırın."
        exit 1
    fi

    trap cleanup_on_exit EXIT INT TERM

    prepare_live_build_workspace
    configure_live_build
    run_live_build

    log_info "Geçici çalışma dizini temizleniyor: ${WORK_DIR}"
    rm -rf "$WORK_DIR"

    log_info "=== Derleme başarıyla tamamlandı ==="
}

main "$@"
