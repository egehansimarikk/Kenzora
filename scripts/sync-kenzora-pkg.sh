#!/usr/bin/env bash
set -euo pipefail

# Kenzora 13 — Tek Kaynaklı (Single Source of Truth) Paket Senkronizasyon Betiği
# config/includes.chroot/ altındaki kanonik dosyaları packages/kenzora-system/ altına kopyalar.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
SRC_ROOT="${REPO_ROOT}/config/includes.chroot"
PKG_ROOT="${REPO_ROOT}/packages/kenzora-system"

timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

log_info() {
    printf '[%s] [sync-kenzora-pkg] [INFO]  %s\n' "$(timestamp)" "$*"
}

log_error() {
    printf '[%s] [sync-kenzora-pkg] [ERROR] %s\n' "$(timestamp)" "$*" >&2
}

copy_file() {
    local rel_path="$1"
    local src="${SRC_ROOT}/${rel_path}"
    local dst="${PKG_ROOT}/${rel_path}"

    if [[ ! -f "$src" ]]; then
        log_error "Kaynak dosya bulunamadı: ${src}"
        exit 1
    fi

    mkdir -p "$(dirname -- "$dst")"
    cp -a "$src" "$dst"
    log_info "Dosya senkronize edildi: ${rel_path}"
}

copy_dir() {
    local rel_dir="$1"
    local src="${SRC_ROOT}/${rel_dir}"
    local dst="${PKG_ROOT}/${rel_dir}"

    if [[ ! -d "$src" ]]; then
        log_error "Kaynak dizin bulunamadı: ${src}"
        exit 1
    fi

    mkdir -p "$dst"
    cp -a "${src}/." "${dst}/"
    log_info "Dizin senkronize edildi: ${rel_dir}/"
}

main() {
    if [[ ! -d "$SRC_ROOT" ]]; then
        log_error "config/includes.chroot dizini bulunamadı: ${SRC_ROOT}"
        exit 1
    fi

    if [[ ! -f "${PKG_ROOT}/DEBIAN/control" ]]; then
        log_error "packages/kenzora-system/DEBIAN/control bulunamadı: ${PKG_ROOT}/DEBIAN/control"
        exit 1
    fi

    log_info "Kanonik Kenzora 13 dosyaları packages/kenzora-system/ altına senkronize ediliyor..."

    # İdempotent temizlik: önceki senkronizasyondan kalan payload dizinlerini temizle (DEBIAN korunur)
    rm -rf "${PKG_ROOT}/etc" "${PKG_ROOT}/usr"

    # Görsel marka & masaüstü varsayılanları
    copy_dir "usr/share/backgrounds/kenzora"
    copy_dir "usr/share/themes/Kenzora-Dark"
    copy_file "usr/share/icons/hicolor/scalable/apps/kenzora-logo.svg"
    copy_file "etc/dconf/profile/user"
    copy_file "etc/dconf/db/local.d/00-kenzora-budgie"
    copy_file "etc/lightdm/slick-greeter.conf"
    copy_dir "etc/skel/.config"
    copy_file "usr/local/bin/kenzora-look"
    copy_file "usr/local/bin/kenzora-look-gui"
    copy_file "usr/share/applications/kenzora-look.desktop"

    # Oyun & çekirdek iyileştirmeleri
    copy_file "etc/sysctl.d/99-kenzora-gaming.conf"

    # Çevre birimi (WebHID) ve USB DAC udev kuralları
    shopt -s nullglob
    local udev_rules=("${SRC_ROOT}/etc/udev/rules.d/"*-kenzora-*.rules)
    shopt -u nullglob
    if [[ "${#udev_rules[@]}" -eq 0 ]]; then
        log_error "Kaynak udev kuralları bulunamadı: ${SRC_ROOT}/etc/udev/rules.d/*-kenzora-*.rules"
        exit 1
    fi
    for rule_path in "${udev_rules[@]}"; do
        copy_file "etc/udev/rules.d/$(basename -- "$rule_path")"
    done

    # PipeWire / WirePlumber yüksek çözünürlüklü düşük gecikmeli ses yapılandırması
    copy_dir "etc/pipewire/pipewire.conf.d"
    copy_dir "etc/wireplumber/wireplumber.conf.d"
    copy_file "etc/security/limits.d/99-kenzora-audio.conf"

    # İzinleri Debian Policy standartlarına göre normalize et
    find "${PKG_ROOT}/etc" "${PKG_ROOT}/usr" -type d -exec chmod 0755 {} +
    find "${PKG_ROOT}/etc" "${PKG_ROOT}/usr" -type f -exec chmod 0644 {} +
    chmod 0755 "${PKG_ROOT}/usr/local/bin/kenzora-look" "${PKG_ROOT}/usr/local/bin/kenzora-look-gui"

    chmod 0755 "${PKG_ROOT}/DEBIAN" "${PKG_ROOT}/DEBIAN/postinst"
    chmod 0644 "${PKG_ROOT}/DEBIAN/control"

    local synced_count
    synced_count="$(find "${PKG_ROOT}/etc" "${PKG_ROOT}/usr" \( -type f -o -type l \) | wc -l | tr -d '[:space:]')"
    log_info "Senkronizasyon tamamlandı: toplam ${synced_count} dosya ve bağlantı packages/kenzora-system/ içine kopyalandı."
}

main "$@"
