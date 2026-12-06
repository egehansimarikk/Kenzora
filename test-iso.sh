#!/usr/bin/env bash
set -euo pipefail

# Kenzora — QEMU/KVM Yerel ISO Test Betiği
# Lisans: GPL-3.0

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ISO_PATH="${SCRIPT_DIR}/out/kenzora-13-cinnamon-amd64.iso"
RAM_MB=4096
CPUS=4
USE_UEFI=false

timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

log_info() {
    printf '[%s] [INFO]  %s\n' "$(timestamp)" "$*"
}

log_error() {
    printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2
}

usage() {
    cat <<EOF
Kullanım: $0 [SEÇENEKLER]

Seçenekler:
  --iso <yol>   Test edilecek ISO dosyasının yolu (varsayılan: out/kenzora-13-cinnamon-amd64.iso)
  --ram <MB>    Sanal makine belleği (varsayılan: 4096)
  --cpus <N>    Sanal CPU çekirdek sayısı (varsayılan: 4)
  --uefi        OVMF kullanarak UEFI modunda başlat
  -h, --help    Bu yardım mesajını gösterir
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --iso)
                ISO_PATH="$2"
                shift 2
                ;;
            --ram)
                RAM_MB="$2"
                shift 2
                ;;
            --cpus)
                CPUS="$2"
                shift 2
                ;;
            --uefi)
                USE_UEFI=true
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

find_ovmf() {
    local candidates=(
        "/usr/share/OVMF/OVMF_CODE_4M.fd"
        "/usr/share/OVMF/OVMF_CODE.fd"
        "/usr/share/ovmf/OVMF.fd"
    )
    for fw in "${candidates[@]}"; do
        if [[ -f "$fw" ]]; then
            printf '%s\n' "$fw"
            return 0
        fi
    done
    return 1
}

main() {
    parse_args "$@"

    if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
        log_error "qemu-system-x86_64 bulunamadı. Kurulum: sudo apt install -y qemu-system-x86"
        exit 1
    fi

    if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
        log_error "/dev/kvm erişilemiyor. KVM etkin olduğundan ve kullanıcının 'kvm' grubunda olduğundan emin olun."
        exit 1
    fi

    if [[ ! -f "$ISO_PATH" ]]; then
        log_error "ISO dosyası bulunamadı: ${ISO_PATH}"
        log_error "Önce 'sudo ./build.sh' komutu ile ISO dosyasını derleyin."
        exit 1
    fi

    local qemu_args=(
        -enable-kvm
        -cpu host
        -m "$RAM_MB"
        -smp "$CPUS"
        -vga virtio
        -usb
        -device qemu-xhci
        -device ich9-intel-hda
        -device hda-duplex
        -boot d
        -cdrom "$ISO_PATH"
    )

    if [[ "$USE_UEFI" == true ]]; then
        local ovmf_path=""
        if ! ovmf_path="$(find_ovmf)"; then
            log_error "UEFI (OVMF) firmware dosyası bulunamadı. Kurulum: sudo apt install -y ovmf"
            exit 1
        fi
        log_info "UEFI firmware kullanılıyor: ${ovmf_path}"
        qemu_args+=(-drive "if=pflash,format=raw,readonly=on,file=${ovmf_path}")
    fi

    log_info "Kenzora ISO QEMU/KVM ile başlatılıyor..."
    log_info "  ISO  : ${ISO_PATH}"
    log_info "  RAM  : ${RAM_MB} MB | CPU: ${CPUS} | VGA: virtio | UEFI: ${USE_UEFI}"

    exec qemu-system-x86_64 "${qemu_args[@]}"
}

main "$@"
