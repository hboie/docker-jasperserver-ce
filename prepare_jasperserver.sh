#!/usr/bin/env bash
set -euo pipefail

VERSION="7.8.0"
ZIP_NAME="TIB_js-jrs-cp_${VERSION}_bin.zip"
DOWNLOAD_URL="https://sourceforge.net/projects/jr-community-installers/files/Server/${ZIP_NAME}/download"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOURCES_DIR="${ROOT_DIR}/resources"
TARGET_DIR="${RESOURCES_DIR}/jasperreports-server-cp-${VERSION}-bin"
ZIP_PATH="${RESOURCES_DIR}/${ZIP_NAME}"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "Repo root:   ${ROOT_DIR}"
echo "Resources:   ${RESOURCES_DIR}"
echo "Target dir:   ${TARGET_DIR}"
echo "Temp dir:     ${TMP_DIR}"
echo

mkdir -p "${RESOURCES_DIR}"

# Alten Zielordner entfernen, damit wir sauber neu aufbauen
if [[ -d "${TARGET_DIR}" ]]; then
  echo "Entferne altes Zielverzeichnis: ${TARGET_DIR}"
  rm -rf "${TARGET_DIR}"
fi
mkdir -p "${TARGET_DIR}"

# ZIP laden
if [[ -f "${ZIP_PATH}" ]]; then
  echo "ZIP bereits vorhanden: ${ZIP_PATH}"
else
  echo "Lade JasperReports Server ${VERSION} herunter..."
  curl -L --fail --retry 3 --output "${ZIP_PATH}" "${DOWNLOAD_URL}"
fi

# Entpacken in Temp-Verzeichnis
echo "Entpacke ZIP nach Temp-Verzeichnis..."
unzip -q "${ZIP_PATH}" -d "${TMP_DIR}"

# Top-Level-Inhalt bestimmen
TOP_LEVEL_DIRS=()
while IFS= read -r -d '' d; do
  TOP_LEVEL_DIRS+=("$d")
done < <(find "${TMP_DIR}" -mindepth 1 -maxdepth 1 -type d -print0)

TOP_LEVEL_FILES=()
while IFS= read -r -d '' f; do
  TOP_LEVEL_FILES+=("$f")
done < <(find "${TMP_DIR}" -mindepth 1 -maxdepth 1 -type f -print0)

# Wenn genau ein Top-Level-Ordner existiert, dessen Inhalt verwenden
if [[ "${#TOP_LEVEL_DIRS[@]}" -eq 1 && "${#TOP_LEVEL_FILES[@]}" -eq 0 ]]; then
  SOURCE_ROOT="${TOP_LEVEL_DIRS[0]}"
  echo "Erkannter Top-Level-Ordner: ${SOURCE_ROOT}"
else
  echo "Warnung: ZIP hat mehrere Top-Level-Einträge oder Files im Root."
  echo "Es wird der gesamte Inhalt aus dem Temp-Verzeichnis übernommen."
  SOURCE_ROOT="${TMP_DIR}"
fi

# Inhalt nach TARGET_DIR kopieren
echo "Kopiere Inhalt nach ${TARGET_DIR} ..."
shopt -s dotglob nullglob
cp -a "${SOURCE_ROOT}/." "${TARGET_DIR}/"

# Plausibilitätscheck: WAR muss vorhanden sein
if [[ ! -f "${TARGET_DIR}/jasperserver.war" ]]; then
  echo
  echo "WARNUNG: ${TARGET_DIR}/jasperserver.war wurde nicht gefunden."
  echo "Bitte prüfe die Struktur:"
  find "${TARGET_DIR}" -maxdepth 2 -type f | sed 's#^#  #'
  exit 1
fi
echo "OK: jasperserver.war gefunden."

# WAR in Verzeichnisstruktur entpacken.
# Das Dockerfile erwartet ein entpacktes Webapp-Verzeichnis unter
# ${TARGET_DIR}/jasperserver (COPY .../jasperserver -> webapps/jasperserver)
echo "Entpacke jasperserver.war nach ${TARGET_DIR}/jasperserver ..."
rm -rf "${TARGET_DIR}/jasperserver"
unzip -o -q "${TARGET_DIR}/jasperserver.war" -d "${TARGET_DIR}/jasperserver"

# resfactory.properties in die Webapp einspielen (vgl. unpackWARInstaller-ce.sh)
if [[ -f "${RESOURCES_DIR}/resfactory.properties" ]]; then
  echo "Kopiere resfactory.properties nach WEB-INF/classes ..."
  cp "${RESOURCES_DIR}/resfactory.properties" "${TARGET_DIR}/jasperserver/WEB-INF/classes/"
else
  echo "WARNUNG: ${RESOURCES_DIR}/resfactory.properties nicht gefunden – wird übersprungen."
fi

# Plausibilitätscheck: entpackte Webapp muss vollständig sein
if [[ ! -f "${TARGET_DIR}/jasperserver/WEB-INF/web.xml" ]]; then
  echo
  echo "WARNUNG: ${TARGET_DIR}/jasperserver/WEB-INF/web.xml wurde nicht gefunden."
  echo "Das Entpacken der WAR-Datei ist vermutlich fehlgeschlagen."
  exit 1
fi

echo
echo "OK: jasperserver.war entpackt und Webapp-Struktur vollständig."
echo "Vorbereitung abgeschlossen."
