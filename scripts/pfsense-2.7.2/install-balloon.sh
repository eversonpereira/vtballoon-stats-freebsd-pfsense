#!/bin/sh
#
# Instalador do vtballoon_stats para pfSense CE 2.7.2 / FreeBSD 14.0-CURRENT.
# O modulo foi compilado para kern.osreldate 1400094.
#
# Autor: Everson J F Pereira
#
# Uso:
#   /bin/sh install-vtballoon-stats.sh
#   /bin/sh install-vtballoon-stats.sh --reboot
#
# Opcional:
#   BASE_URL=OS=https://raw.githubusercontent.com/eversonpereira/vtballoon-stats-freebsd-pfsense/refs/heads/main \
#     /bin/sh install-vtballoon-stats.sh
#

set -eu

BASE_URL="${BASE_URL:-https://raw.githubusercontent.com/eversonpereira/vtballoon-stats-freebsd-pfsense/refs/heads/main}"
OS="pfsense-2.7.2"
MODULE="vtballoon_stats.ko"
MODULE_URL="${BASE_URL}/releases/${OS}/${MODULE}"
CHECKSUM_URL="${MODULE_URL}.sha256"

DEST_DIR="/boot/modules"
DEST_FILE="${DEST_DIR}/${MODULE}"
LOADER_CONF="/boot/loader.conf.local"

EXPECTED_OSREL="1400094"
EXPECTED_PFSENSE_PREFIX="2.7.2"

REBOOT_AFTER=0
case "${1:-}" in
    "")
        ;;
    --reboot)
        REBOOT_AFTER=1
        ;;
    *)
        echo "Uso: $0 [--reboot]" >&2
        exit 2
        ;;
esac

die()
{
    echo "ERRO: $*" >&2
    exit 1
}

[ "$(id -u)" -eq 0 ] || die "execute como root."

ACTUAL_OSREL="$(uname -K)"
[ "${ACTUAL_OSREL}" = "${EXPECTED_OSREL}" ] ||
    die "kernel incompativel: esperado ${EXPECTED_OSREL}, encontrado ${ACTUAL_OSREL}."

PFSENSE_VERSION="$(cat /etc/version 2>/dev/null || true)"
case "${PFSENSE_VERSION}" in
    "${EXPECTED_PFSENSE_PREFIX}"*)
        ;;
    *)
        die "pfSense incompativel: esperado ${EXPECTED_PFSENSE_PREFIX}.x, encontrado '${PFSENSE_VERSION:-desconhecido}'."
        ;;
esac

command -v fetch >/dev/null 2>&1 || die "comando fetch nao encontrado."
command -v sha256 >/dev/null 2>&1 || die "comando sha256 nao encontrado."

TMPDIR_INSTALL="$(mktemp -d /tmp/vtballoon_stats.XXXXXX)"
trap 'rm -rf "${TMPDIR_INSTALL}"' EXIT HUP INT TERM

TMP_MODULE="${TMPDIR_INSTALL}/${MODULE}"
TMP_CHECKSUM="${TMPDIR_INSTALL}/${MODULE}.sha256"
TMP_LOADER="${TMPDIR_INSTALL}/loader.conf.local"

echo "Baixando ${MODULE_URL}..."
fetch -q -o "${TMP_MODULE}" "${MODULE_URL}" ||
    die "falha ao baixar o modulo."

echo "Baixando ${CHECKSUM_URL}..."
fetch -q -o "${TMP_CHECKSUM}" "${CHECKSUM_URL}" ||
    die "falha ao baixar o checksum."

EXPECTED_SHA="$(
    awk '
        {
            for (i = 1; i <= NF; i++) {
                value = $i
                gsub(/\r/, "", value)
                if (length(value) == 64 && value !~ /[^0-9A-Fa-f]/) {
                    print tolower(value)
                    exit
                }
            }
        }
    ' "${TMP_CHECKSUM}"
)"

case "${EXPECTED_SHA}" in
    ""|*[!0-9a-f]*)
        die "arquivo de checksum invalido."
        ;;
esac

[ "${#EXPECTED_SHA}" -eq 64 ] ||
    die "checksum invalido: esperado SHA-256 com 64 caracteres."

ACTUAL_SHA="$(sha256 -q "${TMP_MODULE}")"
[ "${ACTUAL_SHA}" = "${EXPECTED_SHA}" ] ||
    die "checksum divergente. Esperado ${EXPECTED_SHA}, obtido ${ACTUAL_SHA}."

file "${TMP_MODULE}" | grep -q 'ELF 64-bit.*relocatable' ||
    die "o arquivo baixado nao parece ser um modulo ELF amd64 valido."

mkdir -p "${DEST_DIR}"

if [ -f "${LOADER_CONF}" ]; then
    BACKUP="${LOADER_CONF}.before-vtballoon-stats.$(date +%Y%m%d%H%M%S)"
    cp -p "${LOADER_CONF}" "${BACKUP}"
    echo "Backup criado: ${BACKUP}"
else
    : > "${LOADER_CONF}"
    chmod 0644 "${LOADER_CONF}"
fi

install -o root -g wheel -m 0555 "${TMP_MODULE}" "${DEST_FILE}"

awk '
    !/^[[:space:]]*vtballoon_stats_load=/ &&
    !/^[[:space:]]*kernel="kernel\.vtballoon"/
' "${LOADER_CONF}" > "${TMP_LOADER}"

printf '\nvtballoon_stats_load="YES"\n' >> "${TMP_LOADER}"
install -o root -g wheel -m 0644 "${TMP_LOADER}" "${LOADER_CONF}"

INSTALLED_SHA="$(sha256 -q "${DEST_FILE}")"
[ "${INSTALLED_SHA}" = "${EXPECTED_SHA}" ] ||
    die "o modulo instalado falhou na verificacao final."

echo
echo "Instalacao concluida."
echo "pfSense: ${PFSENSE_VERSION}"
echo "Kernel ABI: ${ACTUAL_OSREL}"
echo "Modulo: ${DEST_FILE}"
echo "SHA-256: ${INSTALLED_SHA}"
echo "Configuracao: vtballoon_stats_load=\"YES\""
echo

if kldstat 2>/dev/null | grep -q '[[:space:]]vtballoon_stats\.ko$'; then
    echo "O modulo ja esta carregado nesta inicializacao."
    echo "Reinicie apenas se o arquivo instalado for uma versao nova."
else
    echo "Reinicie o pfSense para o modulo assumir o dispositivo VirtIO Balloon."
fi

if [ "${REBOOT_AFTER}" -eq 1 ]; then
    echo "Reiniciando..."
    reboot
fi
