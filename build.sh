#!/usr/bin/env bash
set -euo pipefail

# Kenzora — Saf debootstrap + chroot + mksquashfs + grub-mkrescue ISO Derleme Betiği
# Lisans: GPL-3.0

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${SCRIPT_DIR}/work"
CHROOT_DIR="${WORK_DIR}/chroot"
ISO_DIR="${WORK_DIR}/iso"
CASPER_DIR="${ISO_DIR}/casper"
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
CHROOT_MOUNTED=false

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
    local required_cmds=(debootstrap mksquashfs xorriso grub-mkrescue mformat)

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
        log_error "  sudo apt update && sudo apt install -y debootstrap squashfs-tools xorriso grub-common grub-pc-bin grub-efi-amd64-bin mtools dosfstools ubuntu-keyring"
        return 1
    fi

    log_info "Tüm ortam bağımlılıkları hazır."
    return 0
}

unmount_chroot() {
    local target
    local mounts=(
        "${CHROOT_DIR}/dev/pts"
        "${CHROOT_DIR}/dev"
        "${CHROOT_DIR}/proc"
        "${CHROOT_DIR}/sys"
        "${CHROOT_DIR}/run"
    )

    for target in "${mounts[@]}"; do
        if mountpoint -q "$target" 2>/dev/null; then
            log_info "Bağlantı çözülüyor: ${target}"
            umount -lf "$target" || true
        fi
    done

    CHROOT_MOUNTED=false
}

cleanup_on_exit() {
    if [[ "$CHROOT_MOUNTED" == true ]]; then
        log_warn "Çıkış temizliği: chroot bağlamaları güvenli şekilde çözülüyor..."
        unmount_chroot
    fi
}

mount_chroot() {
    log_info "Chroot sanal dosya sistemleri bağlanıyor (/dev, /dev/pts, /proc, /sys, /run)..."
    mkdir -p "${CHROOT_DIR}/dev" "${CHROOT_DIR}/dev/pts" "${CHROOT_DIR}/proc" "${CHROOT_DIR}/sys" "${CHROOT_DIR}/run"

    mount --bind /dev "${CHROOT_DIR}/dev"
    mount --bind /dev/pts "${CHROOT_DIR}/dev/pts"
    mount --bind /proc "${CHROOT_DIR}/proc"
    mount --bind /sys "${CHROOT_DIR}/sys"
    mount --bind /run "${CHROOT_DIR}/run"
    CHROOT_MOUNTED=true
}

run_in_chroot() {
    chroot "$CHROOT_DIR" /usr/bin/env -i \
        HOME=/root \
        TERM="${TERM:-xterm-256color}" \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        DEBIAN_FRONTEND=noninteractive \
        DEBCONF_NONINTERACTIVE_SEEN=true \
        LC_ALL=C.UTF-8 \
        "$@"
}

prepare_work_dir() {
    log_info "Derleme çalışma alanı hazırlanıyor: ${WORK_DIR}"
    if [[ -d "$CHROOT_DIR" ]]; then
        unmount_chroot
    fi

    rm -rf "$WORK_DIR"
    mkdir -p "$CHROOT_DIR" "$CASPER_DIR" "$OUT_DIR"
}

bootstrap_base_system() {
    log_info "debootstrap ile Ubuntu ${DISTRO_VERSION} (${UBUNTU_CODENAME} / ${ARCH}) temel sistemi kuruluyor..."
    debootstrap --arch="$ARCH" "$UBUNTU_CODENAME" "$CHROOT_DIR" "$MIRROR_MAIN"
}

configure_apt_and_includes() {
    log_info "APT depoları (noble, noble-updates, noble-security) yapılandırılıyor..."
    rm -f "${CHROOT_DIR}/etc/apt/sources.list.d/ubuntu.sources"
    cat > "${CHROOT_DIR}/etc/apt/sources.list" <<EOF
deb ${MIRROR_MAIN} ${UBUNTU_CODENAME} main restricted universe multiverse
deb ${MIRROR_MAIN} ${UBUNTU_CODENAME}-updates main restricted universe multiverse
deb ${MIRROR_SECURITY} ${UBUNTU_CODENAME}-security main restricted universe multiverse
EOF

    log_info "config/includes.chroot/ dosyaları ve nosnap.pref chroot içine kopyalanıyor..."
    cp -a --no-preserve=ownership "${CONFIG_SRC}/includes.chroot/." "${CHROOT_DIR}/"
    chown root:root "${CHROOT_DIR}"

    if [[ ! -f "${CHROOT_DIR}/etc/apt/preferences.d/nosnap.pref" ]]; then
        log_error "nosnap.pref chroot içine kopyalanamadı!"
        exit 1
    fi

    # Chroot içinde ağ/DNS çözünürlüğü için resolv.conf kopyala (host symlink'ine dokunmadan)
    rm -f "${CHROOT_DIR}/etc/resolv.conf"
    cp -L /etc/resolv.conf "${CHROOT_DIR}/etc/resolv.conf"

    # Paket kurulumu sırasında chroot içinde servislerin başlamasını engelle
    cat > "${CHROOT_DIR}/usr/sbin/policy-rc.d" <<'EOF'
#!/bin/sh
exit 101
EOF
    chmod 0755 "${CHROOT_DIR}/usr/sbin/policy-rc.d"
}

install_packages() {
    log_info "config/package-lists/*.list.chroot paket listeleri okunuyor..."
    local packages=()
    local list_file line

    for list_file in "${CONFIG_SRC}/package-lists/"*.list.chroot; do
        [[ -f "$list_file" ]] || continue
        while IFS= read -r line || [[ -n "$line" ]]; do
            line="${line%%#*}"
            line="${line#"${line%%[![:space:]]*}"}"
            line="${line%"${line##*[![:space:]]}"}"
            if [[ -n "$line" ]]; then
                packages+=("$line")
            fi
        done < "$list_file"
    done

    if [[ "${#packages[@]}" -eq 0 ]]; then
        log_error "Hiçbir paket bulunamadı!"
        exit 1
    fi

    log_info "Toplam ${#packages[@]} paket doğrulama ve kurulum için kuyruğa alındı."
    run_in_chroot apt-get update

    local missing_pkgs=()
    local pkg
    for pkg in "${packages[@]}"; do
        if ! run_in_chroot apt-cache show "$pkg" >/dev/null 2>&1; then
            missing_pkgs+=("$pkg")
        fi
    done

    if [[ "${#missing_pkgs[@]}" -gt 0 ]]; then
        log_error "Aşağıdaki paket(ler) ${UBUNTU_CODENAME} deposunda bulunamadı: ${missing_pkgs[*]}"
        exit 1
    fi
    log_info "Tüm paketler ${UBUNTU_CODENAME} deposunda doğrulandı."

    log_info "Paketler chroot içine kuruluyor (apt-get install -y --install-recommends)..."
    run_in_chroot apt-get install -y --install-recommends \
        -o Dpkg::Options::="--force-confdef" \
        -o Dpkg::Options::="--force-confold" \
        "${packages[@]}"

    # Paket kurulumunun üzerine yazabileceği özel yapılandırmaları tekrar senkronize et
    log_info "config/includes.chroot/ dosyaları paket kurulumu sonrası tekrar senkronize ediliyor..."
    cp -a --no-preserve=ownership "${CONFIG_SRC}/includes.chroot/." "${CHROOT_DIR}/"
    chown root:root "${CHROOT_DIR}"
}

run_hooks() {
    local hooks_src="${CONFIG_SRC}/hooks/normal"
    local hooks_dst="${CHROOT_DIR}/tmp/kenzora-hooks"
    local hook hook_name

    if [[ ! -d "$hooks_src" ]]; then
        log_warn "Kanca dizini bulunamadı, atlanıyor: ${hooks_src}"
        return 0
    fi

    log_info "Chroot kanca betikleri (config/hooks/normal/*.hook.chroot) çalıştırılıyor..."
    mkdir -p "$hooks_dst"
    cp -a "${hooks_src}/"*.hook.chroot "$hooks_dst/"
    chmod 0755 "${hooks_dst}/"*.hook.chroot

    for hook in "${hooks_dst}/"*.hook.chroot; do
        [[ -f "$hook" ]] || continue
        hook_name="$(basename "$hook")"
        log_info "  -> Kanca çalıştırılıyor: ${hook_name}"
        run_in_chroot /usr/bin/env bash "/tmp/kenzora-hooks/${hook_name}"
    done

    rm -rf "$hooks_dst"
    log_info "Tüm chroot kancaları başarıyla tamamlandı."
}

regenerate_initramfs() {
    log_info "initramfs-tools yapılandırması (MODULES=most) ve canlı sistem modülleri hazırlanıyor..."
    local initramfs_conf="${CHROOT_DIR}/etc/initramfs-tools/initramfs.conf"
    local modules_file="${CHROOT_DIR}/etc/initramfs-tools/modules"
    local mod

    mkdir -p "${CHROOT_DIR}/etc/initramfs-tools/conf.d"
    if [[ -f "$initramfs_conf" ]]; then
        if grep -Eq '^#?MODULES=' "$initramfs_conf"; then
            sed -i -E 's|^#?MODULES=.*|MODULES=most|' "$initramfs_conf"
        else
            printf '\nMODULES=most\n' >> "$initramfs_conf"
        fi
    else
        printf 'MODULES=most\n' > "$initramfs_conf"
    fi

    # conf.d altında MODULES=dep ezmesi varsa temizle ve MODULES=most zorla
    cat > "${CHROOT_DIR}/etc/initramfs-tools/conf.d/99-kenzora-live.conf" <<'EOF'
# Kenzora — Canlı ISO ve donanım uyumluluğu için tam modül kümesi
MODULES=most
EOF
    chmod 0644 "${CHROOT_DIR}/etc/initramfs-tools/conf.d/99-kenzora-live.conf"
    log_info "  [OK] MODULES=most yapılandırması zorlandı."

    touch "$modules_file"
    for mod in overlay squashfs loop isofs iso9660 nls_utf8 nls_cp437; do
        if ! grep -qx "$mod" "$modules_file"; then
            printf '%s\n' "$mod" >> "$modules_file"
            log_info "  + Modül eklendi: ${mod} -> /etc/initramfs-tools/modules"
        fi
    done

    local kdir kver built_count=0
    local overlay_mod initrd_path initrd_list builtin_file config_file req_mod req_cfg
    for kdir in "${CHROOT_DIR}/lib/modules/"*; do
        [[ -d "$kdir" ]] || continue
        kver="$(basename "$kdir")"
        builtin_file="${kdir}/modules.builtin"
        config_file="${CHROOT_DIR}/boot/config-${kver}"

        overlay_mod="$(find "$kdir" -type f -name 'overlay.ko*' | head -n 1 || true)"
        if [[ -n "$overlay_mod" ]]; then
            log_info "  [OK] Çekirdek ${kver} overlay modülü mevcut: ${overlay_mod#"${CHROOT_DIR}"}"
        elif [[ -f "$builtin_file" ]] && grep -Eq '(^|/)overlay\.ko$' "$builtin_file"; then
            log_info "  [OK] Çekirdek ${kver} overlay desteği yerleşik (modules.builtin)."
        else
            log_error "Çekirdek ${kver} içinde overlay.ko* modülü veya yerleşik desteği bulunamadı (${kdir})!"
            exit 1
        fi

        log_info "  -> depmod -a ${kver} çalıştırılıyor..."
        run_in_chroot depmod -a "$kver"

        initrd_path="/boot/initrd.img-${kver}"
        rm -f "${CHROOT_DIR}${initrd_path}" "${CHROOT_DIR}${initrd_path}.bak"

        log_info "  -> update-initramfs -c -k ${kver} ile initrd sıfırdan oluşturuluyor..."
        run_in_chroot update-initramfs -c -k "$kver"

        if [[ ! -f "${CHROOT_DIR}${initrd_path}" ]]; then
            log_error "Initrd oluşturulamadı: ${initrd_path}"
            exit 1
        fi

        log_info "  -> lsinitramfs ve modules.builtin ile ${initrd_path} içeriği doğrulanıyor..."
        initrd_list="$(run_in_chroot lsinitramfs "$initrd_path")"

        for req_mod in overlay squashfs isofs loop; do
            case "$req_mod" in
                overlay)  req_cfg="CONFIG_OVERLAY_FS=y" ;;
                squashfs) req_cfg="CONFIG_SQUASHFS=y" ;;
                isofs)    req_cfg="CONFIG_ISO9660_FS=y" ;;
                loop)     req_cfg="CONFIG_BLK_DEV_LOOP=y" ;;
            esac

            if grep -Eq "(^|/)${req_mod}\.ko(\.(zst|xz|gz))?$" <<< "$initrd_list"; then
                log_info "  [OK] ${req_mod}: initrd içinde yüklenebilir modül olarak doğrulandı."
            elif [[ -f "$builtin_file" ]] && grep -Eq "(^|/)${req_mod}\.ko$" "$builtin_file"; then
                log_info "  [OK] ${req_mod}: çekirdekte yerleşik (modules.builtin) olarak doğrulandı."
            elif [[ -f "$config_file" ]] && grep -Fxq "$req_cfg" "$config_file"; then
                log_info "  [OK] ${req_mod}: çekirdekte yerleşik (${req_cfg}) olarak doğrulandı."
            else
                log_error "KRİTİK HATA: ${initrd_path} içinde ${req_mod}.ko* bulunamadı ve çekirdekte yerleşik değil!"
                exit 1
            fi
        done

        if ! grep -Eq '(^|/)scripts/casper$' <<< "$initrd_list"; then
            log_error "KRİTİK HATA: ${initrd_path} içinde casper betiği (scripts/casper) bulunamadı!"
            exit 1
        fi
        if ! grep -Eq '(^|/)modules\.dep$' <<< "$initrd_list"; then
            log_error "KRİTİK HATA: ${initrd_path} içinde modules.dep bulunamadı!"
            exit 1
        fi

        log_info "  [OK] Initrd doğrulandı (${kver}):"
        { grep -E '(^|/)(overlay|squashfs|isofs|loop)\.ko(\.(zst|xz|gz))?$|(^|/)scripts/casper$|(^|/)modules\.(dep|builtin)$|(^|/)sbin/modprobe$' <<< "$initrd_list" || true; } | sed 's/^/        /'
        built_count=$((built_count + 1))
    done

    if [[ "$built_count" -eq 0 ]]; then
        log_error "${CHROOT_DIR}/lib/modules/ altında hiçbir çekirdek modül dizini bulunamadı!"
        exit 1
    fi
}

cleanup_chroot() {
    log_info "filesystem.manifest üretiliyor..."
    run_in_chroot dpkg-query -W --showformat='${Package} ${Version}\n' > "${CASPER_DIR}/filesystem.manifest"

    log_info "Chroot içi temizlik (policy-rc.d, apt-get clean, /tmp, önbellekler) yapılıyor..."
    rm -f "${CHROOT_DIR}/usr/sbin/policy-rc.d"
    run_in_chroot apt-get autoremove --purge -y
    run_in_chroot apt-get clean

    rm -rf "${CHROOT_DIR}/tmp/"* "${CHROOT_DIR}/tmp/".[!.]* "${CHROOT_DIR}/tmp/"..?* 2>/dev/null || true
    rm -rf "${CHROOT_DIR}/var/cache/apt/archives/"*.deb "${CHROOT_DIR}/var/cache/apt/archives/partial/"* 2>/dev/null || true
    rm -rf "${CHROOT_DIR}/var/lib/apt/lists/"* 2>/dev/null || true
    truncate -s 0 "${CHROOT_DIR}/etc/machine-id" 2>/dev/null || true
    rm -f "${CHROOT_DIR}/var/lib/dbus/machine-id"

    unmount_chroot

    # resolv.conf bağlantısını hedef sistem için sıfırla
    if [[ -e "${CHROOT_DIR}/usr/lib/systemd/systemd-resolved" ]]; then
        ln -sf ../run/systemd/resolve/stub-resolv.conf "${CHROOT_DIR}/etc/resolv.conf"
    else
        truncate -s 0 "${CHROOT_DIR}/etc/resolv.conf"
    fi
}

build_squashfs_and_casper() {
    log_info "Çekirdek (vmlinuz) ve eşleşen initrd dosyaları work/iso/casper/ içine kopyalanıyor..."
    local kernel_src kernel_base kver initrd_src

    kernel_src="$(find "${CHROOT_DIR}/boot" -maxdepth 1 -type f -name 'vmlinuz-*' | sort -V | tail -n 1 || true)"
    if [[ -z "$kernel_src" ]]; then
        log_error "${CHROOT_DIR}/boot içinde çekirdek (vmlinuz-*) bulunamadı!"
        ls -la "${CHROOT_DIR}/boot" >&2 || true
        exit 1
    fi

    kernel_base="$(basename "$kernel_src")"
    kver="${kernel_base#vmlinuz-}"
    initrd_src="${CHROOT_DIR}/boot/initrd.img-${kver}"

    if [[ ! -f "$initrd_src" ]]; then
        log_error "Seçilen çekirdek (${kernel_base}) ile eşleşen initrd bulunamadı: ${initrd_src}"
        ls -la "${CHROOT_DIR}/boot" >&2 || true
        exit 1
    fi

    if [[ ! -d "${CHROOT_DIR}/lib/modules/${kver}" ]]; then
        log_error "Seçilen çekirdek (${kver}) için /lib/modules/${kver} dizini bulunamadı!"
        exit 1
    fi

    log_info "  Çekirdek sürümü: ${kver}"
    log_info "  Çekirdek:        ${kernel_base} -> casper/vmlinuz"
    log_info "  Initrd:          initrd.img-${kver} -> casper/initrd"
    cp "$kernel_src" "${CASPER_DIR}/vmlinuz"
    cp "$initrd_src" "${CASPER_DIR}/initrd"
    ls -lh "${CASPER_DIR}/vmlinuz" "${CASPER_DIR}/initrd"

    log_info "filesystem.size hesaplanıyor..."
    du -sx --block-size=1 "$CHROOT_DIR" | cut -f1 > "${CASPER_DIR}/filesystem.size"

    log_info "Kök dosya sistemi zstd (seviye 15) ile sıkıştırılıyor (mksquashfs)..."
    mksquashfs \
        "$CHROOT_DIR" \
        "${CASPER_DIR}/filesystem.squashfs" \
        -comp zstd \
        -Xcompression-level 15 \
        -noappend
}

build_hybrid_iso() {
    log_info "BIOS + UEFI hibrit ISO oluşturuluyor (grub-mkrescue / xorriso)..."

    if [[ ! -f "${CASPER_DIR}/filesystem.squashfs" ]]; then
        log_error "SquashFS kök dosya sistemi bulunamadı: ${CASPER_DIR}/filesystem.squashfs"
        ls -la "$ISO_DIR" "$CASPER_DIR" >&2 || true
        exit 1
    fi

    if [[ ! -f "${CASPER_DIR}/vmlinuz" || ! -f "${CASPER_DIR}/initrd" ]]; then
        log_error "Casper dizininde vmlinuz veya initrd bulunamadı!"
        ls -la "$CASPER_DIR" >&2 || true
        exit 1
    fi

    mkdir -p "${ISO_DIR}/.disk" "${ISO_DIR}/boot/grub"
    printf '%s %s (%s) - %s\n' "$DISTRO_NAME" "$DISTRO_VERSION" "$UBUNTU_CODENAME" "$ARCH" > "${ISO_DIR}/.disk/info"
    touch "${ISO_DIR}/.disk/base_installable"
    printf 'full_cd/single\n' > "${ISO_DIR}/.disk/cd_type"

    cat > "${ISO_DIR}/boot/grub/grub.cfg" <<EOF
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
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}

menuentry "${DISTRO_NAME} ${DISTRO_VERSION} LTS (Safe Graphics)" {
    set gfxpayload=keep
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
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
        "$ISO_DIR" \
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

    trap cleanup_on_exit EXIT INT TERM

    prepare_work_dir
    bootstrap_base_system
    configure_apt_and_includes
    mount_chroot
    install_packages
    run_hooks
    regenerate_initramfs
    cleanup_chroot
    build_squashfs_and_casper
    build_hybrid_iso

    log_info "=== Derleme başarıyla tamamlandı ==="
}

main "$@"
