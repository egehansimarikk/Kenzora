#!/usr/bin/env bash
set -euo pipefail

# Kenzora — Resmi Ubuntu 24.04 LTS Taban ISO Özelleştirme (extract -> chroot -> repack) Betiği
# Lisans: GPL-3.0

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="${BASE_ISO_CACHE_DIR:-${SCRIPT_DIR}/cache}"
WORK_DIR="${SCRIPT_DIR}/work"
CHROOT_DIR="${WORK_DIR}/chroot"
ISO_DIR="${WORK_DIR}/iso"
LAYERS_DIR="${WORK_DIR}/layers"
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

BASE_RELEASE_PRIMARY="https://cdimage.ubuntu.com/kubuntu/releases/24.04.2/release"
BASE_RELEASE_FALLBACK="https://cdimage.ubuntu.com/kubuntu/releases/24.04/release"
BASE_ISO_URL="${BASE_ISO_URL:-}"
BASE_ISO_SHA256="${BASE_ISO_SHA256:-}"
BASE_ISO_FILENAME=""
BASE_ISO_PATH=""

CHECK_ONLY=false
CHROOT_MOUNTED=false
LAYERS_MOUNTED=false
HELD_KERNEL_PKGS=()
LAYER_MOUNT_POINTS=()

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

Ortam Değişkenleri (isteğe bağlı):
  BASE_ISO_URL         Özel taban ISO indirme adresi
  BASE_ISO_SHA256      Özel taban ISO için beklenen SHA-256 özeti
  BASE_ISO_CACHE_DIR   Taban ISO önbellek dizini (varsayılan: ./cache)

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
    local required_cmds=(aria2c curl sha256sum xorriso unsquashfs mksquashfs python3)

    log_info "Derleme ortamı bağımlılıkları kontrol ediliyor..."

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

    if [[ ! -d "${CONFIG_SRC}/package-lists" || ! -d "${CONFIG_SRC}/includes.chroot" || ! -d "${CONFIG_SRC}/hooks/normal" ]]; then
        log_error "  [EKSİK] config/{package-lists,includes.chroot,hooks/normal} alt dizinlerinden biri eksik."
        missing=1
    fi

    if [[ "$missing" -ne 0 ]]; then
        log_error "Eksik bağımlılıklar tespit edildi. Kurulum için:"
        log_error "  sudo apt update && sudo apt install -y aria2 curl ca-certificates squashfs-tools xorriso python3"
        return 1
    fi

    log_info "Tüm ortam bağımlılıkları hazır."
    return 0
}

unmount_layers() {
    local mnt
    if mountpoint -q "${LAYERS_DIR}/merged" 2>/dev/null; then
        log_info "Overlay katman bağlantısı çözülüyor: ${LAYERS_DIR}/merged"
        umount -lf "${LAYERS_DIR}/merged" || true
    fi

    for (( idx=${#LAYER_MOUNT_POINTS[@]}-1; idx>=0; idx-- )); do
        mnt="${LAYER_MOUNT_POINTS[$idx]}"
        if mountpoint -q "$mnt" 2>/dev/null; then
            log_info "SquashFS katman bağlantısı çözülüyor: ${mnt}"
            umount -lf "$mnt" || true
        fi
    done

    LAYER_MOUNT_POINTS=()
    LAYERS_MOUNTED=false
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
    if [[ "$LAYERS_MOUNTED" == true ]]; then
        log_warn "Çıkış temizliği: squashfs katman bağlamaları çözülüyor..."
        unmount_layers
    fi
}

mount_chroot() {
    log_info "Chroot sanal dosya sistemleri bağlanıyor (/dev, /dev/pts, /proc, /sys, /run)..."
    mkdir -p "${CHROOT_DIR}/dev" "${CHROOT_DIR}/dev/pts" "${CHROOT_DIR}/proc" "${CHROOT_DIR}/sys" "${CHROOT_DIR}/run"

    mount --bind /dev "${CHROOT_DIR}/dev"
    mount --bind /dev/pts "${CHROOT_DIR}/dev/pts"
    mount --bind /proc "${CHROOT_DIR}/proc"
    mount --bind /sys "${CHROOT_DIR}/sys"
    mount -t tmpfs tmpfs "${CHROOT_DIR}/run"
    mkdir -p "${CHROOT_DIR}/run/lock"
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
    if [[ -d "$LAYERS_DIR" ]]; then
        unmount_layers
    fi

    rm -rf "$WORK_DIR"
    mkdir -p "$CACHE_DIR" "$ISO_DIR" "$CHROOT_DIR" "$OUT_DIR"
}

resolve_base_iso_metadata() {
    local release_base sha_file line

    if [[ -n "$BASE_ISO_URL" && -n "$BASE_ISO_SHA256" ]]; then
        BASE_ISO_FILENAME="$(basename "${BASE_ISO_URL%%\?*}")"
        BASE_ISO_PATH="${CACHE_DIR}/${BASE_ISO_FILENAME}"
        log_info "Özel taban ISO yapılandırması kullanılıyor: ${BASE_ISO_URL}"
        return 0
    fi

    sha_file="${WORK_DIR}/SHA256SUMS"
    for release_base in "$BASE_RELEASE_PRIMARY" "$BASE_RELEASE_FALLBACK"; do
        log_info "Resmi SHA256SUMS kontrol ediliyor: ${release_base}/SHA256SUMS"
        if curl -fsSL --connect-timeout 15 --max-time 60 "${release_base}/SHA256SUMS" -o "$sha_file"; then
            line="$(grep -E '\*?kubuntu-24\.04(\.[0-9]+)?-desktop-amd64\.iso$' "$sha_file" | head -n 1 || true)"
            if [[ -n "$line" ]]; then
                BASE_ISO_SHA256="$(awk '{print $1}' <<< "$line")"
                BASE_ISO_FILENAME="$(awk '{print $2}' <<< "$line")"
                BASE_ISO_FILENAME="${BASE_ISO_FILENAME#\*}"
                BASE_ISO_URL="${release_base}/${BASE_ISO_FILENAME}"
                BASE_ISO_PATH="${CACHE_DIR}/${BASE_ISO_FILENAME}"
                log_info "Taban ISO çözümlendi: ${BASE_ISO_FILENAME} (SHA256: ${BASE_ISO_SHA256})"
                return 0
            fi
        else
            log_warn "SHA256SUMS alınamadı: ${release_base}/SHA256SUMS"
        fi
    done

    log_error "Resmi Ubuntu/Kubuntu 24.04 LTS taban ISO metadata bilgisi alınamadı!"
    exit 1
}

verify_iso_sha256() {
    local file_path="$1"
    local expected_sha="$2"
    printf '%s  %s\n' "$expected_sha" "$file_path" | sha256sum -c - >/dev/null 2>&1
}

download_base_iso() {
    resolve_base_iso_metadata

    if [[ -f "$BASE_ISO_PATH" && ! -f "${BASE_ISO_PATH}.aria2" ]]; then
        log_info "Önbellekte taban ISO bulundu, SHA-256 doğrulanıyor: ${BASE_ISO_PATH}"
        if verify_iso_sha256 "$BASE_ISO_PATH" "$BASE_ISO_SHA256"; then
            log_info "  [OK] Önbellekteki taban ISO doğrulandı, indirme atlanıyor."
            return 0
        fi
        log_warn "Önbellekteki taban ISO SHA-256 doğrulamasından geçemedi, yeniden indirilecek."
        rm -f "$BASE_ISO_PATH"
    fi

    log_info "Taban ISO aria2c (-x 16 -s 16) ile indiriliyor: ${BASE_ISO_URL}"
    aria2c \
        -x 16 \
        -s 16 \
        -k 1M \
        --max-tries=5 \
        --retry-wait=5 \
        --continue=true \
        --file-allocation=none \
        --dir="$CACHE_DIR" \
        --out="$BASE_ISO_FILENAME" \
        "$BASE_ISO_URL"

    if [[ ! -f "$BASE_ISO_PATH" ]]; then
        log_error "İndirme tamamlandı ancak ISO dosyası bulunamadı: ${BASE_ISO_PATH}"
        exit 1
    fi

    log_info "İndirilen taban ISO SHA-256 ile doğrulanıyor..."
    if ! verify_iso_sha256 "$BASE_ISO_PATH" "$BASE_ISO_SHA256"; then
        log_error "Taban ISO SHA-256 doğrulaması başarısız! Beklenen: ${BASE_ISO_SHA256}"
        rm -f "$BASE_ISO_PATH"
        exit 1
    fi
    log_info "  [OK] Taban ISO SHA-256 doğrulaması başarılı."
}

extract_base_iso() {
    log_info "Resmi taban ISO içeriği work/iso dizinine çıkarılıyor (xorriso)..."
    xorriso -osirrox on -indev "$BASE_ISO_PATH" -extract / "$ISO_DIR"
    chmod -R u+w "$ISO_DIR"

    if [[ ! -f "${CASPER_DIR}/vmlinuz" || ! -f "${CASPER_DIR}/initrd" ]]; then
        log_error "Taban ISO içinde casper/vmlinuz veya casper/initrd bulunamadı!"
        ls -la "$CASPER_DIR" >&2 || true
        exit 1
    fi
    log_info "  [OK] Çalışan casper/vmlinuz ve casper/initrd iskeleti korundu."

    if [[ -f "${CASPER_DIR}/filesystem.squashfs" ]]; then
        log_info "casper/filesystem.squashfs work/chroot dizinine açılıyor (unsquashfs)..."
        unsquashfs -f -d "$CHROOT_DIR" "${CASPER_DIR}/filesystem.squashfs"
    elif [[ -f "${CASPER_DIR}/minimal.squashfs" ]]; then
        log_info "Katmanlı SquashFS algılandı; katmanlar birleştirilerek work/chroot dizinine aktarılıyor..."
        local layer_candidates=(
            "minimal.squashfs"
            "minimal.standard.squashfs"
            "minimal.live.squashfs"
            "minimal.standard.live.squashfs"
        )
        local layer_name layer_path mnt_dir idx=0
        local lower_dirs=()

        mkdir -p "${LAYERS_DIR}/merged"
        LAYERS_MOUNTED=true

        for layer_name in "${layer_candidates[@]}"; do
            layer_path="${CASPER_DIR}/${layer_name}"
            if [[ -f "$layer_path" ]]; then
                mnt_dir="${LAYERS_DIR}/layer_${idx}"
                mkdir -p "$mnt_dir"
                mount -o loop,ro -t squashfs "$layer_path" "$mnt_dir"
                LAYER_MOUNT_POINTS+=("$mnt_dir")
                if [[ "${#lower_dirs[@]}" -eq 0 ]]; then
                    lower_dirs=("$mnt_dir")
                else
                    lower_dirs=("$mnt_dir" "${lower_dirs[@]}")
                fi
                log_info "  + Katman bağlandı: ${layer_name}"
                idx=$((idx + 1))
            fi
        done

        if [[ "${#lower_dirs[@]}" -eq 0 ]]; then
            log_error "Hiçbir SquashFS katmanı bağlanamadı!"
            exit 1
        fi

        local lowerdir_joined
        lowerdir_joined="$(IFS=:; printf '%s' "${lower_dirs[*]}")"
        mount -t overlay overlay -o "lowerdir=${lowerdir_joined}" "${LAYERS_DIR}/merged"
        cp -a "${LAYERS_DIR}/merged/." "${CHROOT_DIR}/"
        unmount_layers
        rm -rf "$LAYERS_DIR"
    else
        log_error "Taban ISO içinde casper/filesystem.squashfs veya casper/minimal.squashfs bulunamadı!"
        ls -la "$CASPER_DIR" >&2 || true
        exit 1
    fi

    # Eski SquashFS ve manifest dosyalarını temizle (vmlinuz ve initrd korunur)
    rm -f \
        "${CASPER_DIR}/"*.squashfs \
        "${CASPER_DIR}/"*.squashfs.gpg \
        "${CASPER_DIR}/"*.manifest* \
        "${CASPER_DIR}/"*.size

    log_info "Taban kök dosya sistemi work/chroot içine hazırlandı."
    df -h "$WORK_DIR" || true
}

customize_iso_metadata_and_grub() {
    log_info "ISO meta verileri ve GRUB menü girdileri Kenzora 24.04 LTS için güncelleniyor..."

    mkdir -p "${ISO_DIR}/.disk"
    printf '%s %s LTS (%s) - %s\n' "$DISTRO_NAME" "$DISTRO_VERSION" "$UBUNTU_CODENAME" "$ARCH" > "${ISO_DIR}/.disk/info"

    local grub_file
    for grub_file in "${ISO_DIR}/boot/grub/grub.cfg" "${ISO_DIR}/boot/grub/loopback.cfg"; do
        [[ -f "$grub_file" ]] || continue
        python3 - "$grub_file" "$DISTRO_NAME" "$DISTRO_VERSION" <<'PYEOF'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
distro_name = sys.argv[2]
distro_version = sys.argv[3]
text = path.read_text(encoding="utf-8", errors="replace")

# Menü başlıklarını Kenzora olarak güncelle
text = re.sub(r"\bKubuntu\b", f"{distro_name} {distro_version} LTS", text)
text = re.sub(r"Try or Install Ubuntu\b", f"Try or Install {distro_name} {distro_version} LTS", text)
text = re.sub(r"Ubuntu \(safe graphics\)", f"{distro_name} {distro_version} LTS (Safe Graphics)", text, flags=re.IGNORECASE)

# Çok katmanlı layerfs-path ve preseed/ubiquity kalıntılarını temizle (tek casper/filesystem.squashfs açılışı)
text = re.sub(r"\s+layerfs-path=\S+", "", text)
text = re.sub(r"\s+file=/cdrom/preseed/\S+", "", text)
text = re.sub(r"\s+(?:maybe|only)-ubiquity\b", "", text)

# GRUB bekleme süresini en fazla 5 saniye yap
text = re.sub(r"^set\s+timeout=[0-9]+", "set timeout=5", text, flags=re.MULTILINE)

path.write_text(text, encoding="utf-8")
PYEOF
        log_info "  [OK] Güncellendi: ${grub_file#"${ISO_DIR}/"}"
    done

    rm -f "${ISO_DIR}/boot.catalog" "${ISO_DIR}/boot/boot.cat"
}

hold_base_kernel() {
    log_info "Taban ISO çekirdeği (casper/vmlinuz ile uyumlu modüller) derleme süresince kilitleniyor..."
    local pkg
    HELD_KERNEL_PKGS=()

    while IFS= read -r pkg; do
        [[ -n "$pkg" ]] || continue
        HELD_KERNEL_PKGS+=("$pkg")
    done < <(run_in_chroot dpkg-query -W -f='${Package}\t${Status}\n' 'linux-image-*' 'linux-modules-*' 'linux-headers-*' 2>/dev/null | awk '/install ok installed/ {print $1}' || true)

    if [[ "${#HELD_KERNEL_PKGS[@]}" -gt 0 ]]; then
        run_in_chroot apt-mark hold "${HELD_KERNEL_PKGS[@]}" >/dev/null
        log_info "  [OK] Kilitlenen çekirdek paketleri: ${HELD_KERNEL_PKGS[*]}"
    else
        log_warn "Kilitlenecek kurulu çekirdek paketi tespit edilemedi."
    fi
}

unhold_base_kernel() {
    if [[ "${#HELD_KERNEL_PKGS[@]}" -gt 0 ]]; then
        log_info "Hedef sistem güncellemeleri için çekirdek paket kilidi kaldırılıyor..."
        run_in_chroot apt-mark unhold "${HELD_KERNEL_PKGS[@]}" >/dev/null || true
    fi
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

    # Chroot içinde ağ/DNS çözünürlüğü için resolv.conf kopyala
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
    local has_base_kernel=false

    if compgen -G "${CHROOT_DIR}/boot/vmlinuz-*" >/dev/null; then
        has_base_kernel=true
        log_info "Taban ISO çekirdeği mevcut; casper/vmlinuz uyumu için ek linux-generic/linux-image-generic kurulmayacak."
    fi

    for list_file in "${CONFIG_SRC}/package-lists/"*.list.chroot; do
        [[ -f "$list_file" ]] || continue
        while IFS= read -r line || [[ -n "$line" ]]; do
            line="${line%%#*}"
            line="${line#"${line%%[![:space:]]*}"}"
            line="${line%"${line##*[![:space:]]}"}"
            if [[ -z "$line" ]]; then
                continue
            fi
            if [[ "$has_base_kernel" == true && ( "$line" == "linux-generic" || "$line" == "linux-image-generic" ) ]]; then
                continue
            fi
            packages+=("$line")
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

    # Kurulu sistemdeki Plymouth ve modül yapılandırması için chroot içindeki initrd'yi güncelle
    # (ISO üzerindeki casper/vmlinuz ve casper/initrd iskeleti dokunulmadan korunur)
    if compgen -G "${CHROOT_DIR}/boot/initrd.img-*" >/dev/null; then
        log_info "Hedef sistem için chroot içindeki initrd güncelleniyor (update-initramfs -u -k all)..."
        run_in_chroot update-initramfs -u -k all
    fi
}

cleanup_chroot() {
    log_info "Chroot içi temizlik (autoremove, policy-rc.d, apt-get clean, /tmp, önbellekler) yapılıyor..."
    rm -f "${CHROOT_DIR}/usr/sbin/policy-rc.d"
    run_in_chroot apt-get autoremove --purge -y
    run_in_chroot apt-get clean

    unhold_base_kernel

    if ! compgen -G "${CHROOT_DIR}/lib/modules/*" >/dev/null; then
        log_error "${CHROOT_DIR}/lib/modules/ altında çekirdek modül dizini bulunamadı!"
        exit 1
    fi

    log_info "filesystem.manifest üretiliyor..."
    run_in_chroot dpkg-query -W --showformat='${Package} ${Version}\n' > "${CASPER_DIR}/filesystem.manifest"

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

build_squashfs() {
    log_info "filesystem.size hesaplanıyor..."
    du -sx --block-size=1 "$CHROOT_DIR" | cut -f1 > "${CASPER_DIR}/filesystem.size"

    log_info "Kök dosya sistemi zstd (seviye 15) ile sıkıştırılıyor (mksquashfs)..."
    mksquashfs \
        "$CHROOT_DIR" \
        "${CASPER_DIR}/filesystem.squashfs" \
        -comp zstd \
        -Xcompression-level 15 \
        -noappend

    if [[ ! -f "${CASPER_DIR}/filesystem.squashfs" ]]; then
        log_error "SquashFS üretilemedi: ${CASPER_DIR}/filesystem.squashfs"
        exit 1
    fi

    ls -lh "${CASPER_DIR}/filesystem.squashfs" "${CASPER_DIR}/filesystem.size" "${CASPER_DIR}/filesystem.manifest"

    # xorriso öncesinde disk alanı açmak için artık gerekmeyen work/chroot dizinini temizle
    log_info "Disk alanı kazanımı için geçici work/chroot dizini temizleniyor..."
    rm -rf "$CHROOT_DIR"
    df -h "$WORK_DIR" || true
}

build_hybrid_iso() {
    log_info "Orijinal ISO BIOS + UEFI önyükleme yapısıyla hibrit ISO oluşturuluyor (xorriso)..."

    if [[ ! -f "${CASPER_DIR}/filesystem.squashfs" || ! -f "${CASPER_DIR}/vmlinuz" || ! -f "${CASPER_DIR}/initrd" ]]; then
        log_error "Casper bileşenlerinden biri eksik (filesystem.squashfs, vmlinuz veya initrd)!"
        ls -la "$CASPER_DIR" >&2 || true
        exit 1
    fi

    log_info "md5sum.txt yeniden hesaplanıyor..."
    (
        cd "$ISO_DIR"
        rm -f md5sum.txt
        find . -type f ! -name 'md5sum.txt' ! -path './isolinux/*' ! -name 'boot.cat' ! -name 'boot.catalog' -print0 \
            | sort -z \
            | xargs -0 md5sum > md5sum.txt
    )

    local xorriso_boot_args=()
    mapfile -d '' -t xorriso_boot_args < <(
        python3 - "$BASE_ISO_PATH" <<'PYEOF'
import shlex
import subprocess
import sys

base_iso = sys.argv[1]
proc = subprocess.run(
    ["xorriso", "-indev", base_iso, "-report_el_torito", "as_mkisofs"],
    check=True,
    capture_output=True,
    text=True,
)

tokens = shlex.split(proc.stdout)
skip_with_value = {"-V", "-A", "-o", "-iso-level"}
out = []
i = 0
while i < len(tokens):
    tok = tokens[i]
    if tok in skip_with_value:
        i += 2
        continue
    if tok.startswith("--modification-date="):
        i += 1
        continue
    out.append(tok)
    i += 1

sys.stdout.buffer.write(b"\0".join(arg.encode("utf-8") for arg in out) + b"\0")
PYEOF
    )

    if [[ "${#xorriso_boot_args[@]}" -eq 0 ]]; then
        log_error "Taban ISO'dan xorriso önyükleme parametreleri çıkarılamadı!"
        exit 1
    fi

    rm -f "$ISO_OUTPUT"
    xorriso -as mkisofs \
        -r \
        -iso-level 3 \
        -V "KENZORA_2404" \
        -A "${DISTRO_NAME} Linux ${DISTRO_VERSION} LTS" \
        -o "$ISO_OUTPUT" \
        "${xorriso_boot_args[@]}" \
        "$ISO_DIR"

    if [[ ! -f "$ISO_OUTPUT" ]]; then
        log_error "xorriso ISO çıktısını oluşturamadı: ${ISO_OUTPUT}"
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

    log_info "=== ${DISTRO_NAME} ${DISTRO_VERSION} (${UBUNTU_CODENAME}) Resmi Taban ISO Özelleştirme Süreci ==="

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
    download_base_iso
    extract_base_iso
    customize_iso_metadata_and_grub
    configure_apt_and_includes
    mount_chroot
    hold_base_kernel
    install_packages
    run_hooks
    cleanup_chroot
    build_squashfs
    build_hybrid_iso

    log_info "=== Derleme başarıyla tamamlandı ==="
}

main "$@"
