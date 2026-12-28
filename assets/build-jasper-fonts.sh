#!/usr/bin/env bash
set -euo pipefail

SOURCE_DIR="/usr/share/fonts/truetype/msttcorefonts"

# Pfade relativ zum Skript-Verzeichnis auflösen, nicht zum aktuellen
# Arbeitsverzeichnis – so landet die JAR immer in assets/libs/,
# egal von wo das Skript aufgerufen wird.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

WORKDIR="${1:-${SCRIPT_DIR}/jasper-fonts-work}"
OUT_JAR="${2:-${SCRIPT_DIR}/libs/jasper-fonts-1.0.0.jar}"

FONT_DIR="$WORKDIR/fonts"
TMP_DIR="$WORKDIR/tmp"

# Arbeitsverzeichnis nach der Ausführung immer aufräumen (auch bei Fehlern),
# damit keine lizenzpflichtigen Font-Dateien versehentlich im Repo landen.
# Es bleibt ausschließlich die fertige JAR-Datei (OUT_JAR) übrig.
cleanup() {
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

# Checks
if ! command -v jar >/dev/null 2>&1; then
  echo "Fehler: 'jar' wurde nicht gefunden."
  echo "Installiere ein JDK, z. B.: sudo apt install default-jdk"
  exit 1
fi

if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "Fehler: Quellverzeichnis '$SOURCE_DIR' existiert nicht."
  exit 1
fi

# OUT_JAR als absoluten Pfad merken, da wir später ins WORKDIR wechseln
# und das WORKDIR am Ende gelöscht wird.
mkdir -p "$(dirname "$OUT_JAR")"
OUT_JAR="$(cd "$(dirname "$OUT_JAR")" && pwd)/$(basename "$OUT_JAR")"

rm -rf "$WORKDIR"
mkdir -p "$FONT_DIR" "$TMP_DIR"

shopt -s nullglob

first_existing() {
  local f
  for f in "$@"; do
    [[ -f "$f" ]] && { echo "$f"; return 0; }
  done
  return 1
}

add_family() {
  local family="$1"
  local normal="$2"
  local bold="$3"
  local italic="$4"
  local bolditalic="$5"

  if [[ -z "${normal:-}" && -z "${bold:-}" && -z "${italic:-}" && -z "${bolditalic:-}" ]]; then
    return 0
  fi

  {
    echo "    <fontFamily name=\"$family\">"
    [[ -n "${normal:-}" ]]     && echo "        <normal>fonts/$(basename "$normal")</normal>"
    [[ -n "${bold:-}" ]]       && echo "        <bold>fonts/$(basename "$bold")</bold>"
    [[ -n "${italic:-}" ]]     && echo "        <italic>fonts/$(basename "$italic")</italic>"
    [[ -n "${bolditalic:-}" ]] && echo "        <boldItalic>fonts/$(basename "$bolditalic")</boldItalic>"
    echo "        <pdfEmbedded>true</pdfEmbedded>"
    echo "        <pdfEncoding>Identity-H</pdfEncoding>"
    echo "    </fontFamily>"
  } >> "$TMP_DIR/fonts.xml"

  echo "  -> hinzugefügt: $family"
}

echo "Arbeitsverzeichnis: $WORKDIR"
echo "Ziel-JAR: $OUT_JAR"

# Copy only the relevant files
for f in \
  Arial.ttf arial.ttf Arial_Bold.ttf arialbd.ttf Arial_Italic.ttf ariali.ttf Arial_Bold_Italic.ttf arialbi.ttf \
  Times_New_Roman.ttf times.ttf Times_New_Roman_Bold.ttf timesbd.ttf Times_New_Roman_Italic.ttf timesi.ttf Times_New_Roman_Bold_Italic.ttf timesbi.ttf \
  Courier_New.ttf cour.ttf Courier_New_Bold.ttf courbd.ttf Courier_New_Italic.ttf couri.ttf Courier_New_Bold_Italic.ttf courbi.ttf \
  Verdana.ttf verdana.ttf Verdana_Bold.ttf verdanab.ttf Verdana_Italic.ttf verdanai.ttf Verdana_Bold_Italic.ttf verdanaz.ttf \
  Georgia.ttf georgia.ttf Georgia_Bold.ttf georgiab.ttf Georgia_Italic.ttf georgiai.ttf Georgia_Bold_Italic.ttf georgiaz.ttf \
  Trebuchet_MS.ttf trebuc.ttf Trebuchet_MS_Bold.ttf trebucbd.ttf Trebuchet_MS_Italic.ttf trebucit.ttf Trebuchet_MS_Bold_Italic.ttf trebucbi.ttf \
  Comic_Sans_MS.ttf comic.ttf Comic_Sans_MS_Bold.ttf comicbd.ttf \
  Impact.ttf impact.ttf \
  Andale_Mono.ttf andalemo.ttf \
  Webdings.ttf webdings.ttf
do
  if [[ -f "$SOURCE_DIR/$f" ]]; then
    cp "$SOURCE_DIR/$f" "$FONT_DIR/"
  fi
done

cat > "$TMP_DIR/fonts.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<fontFamilies>
EOF

add_family "Arial" \
  "$(first_existing "$SOURCE_DIR/Arial.ttf" "$SOURCE_DIR/arial.ttf")" \
  "$(first_existing "$SOURCE_DIR/Arial_Bold.ttf" "$SOURCE_DIR/arialbd.ttf")" \
  "$(first_existing "$SOURCE_DIR/Arial_Italic.ttf" "$SOURCE_DIR/ariali.ttf")" \
  "$(first_existing "$SOURCE_DIR/Arial_Bold_Italic.ttf" "$SOURCE_DIR/arialbi.ttf")"

add_family "Times New Roman" \
  "$(first_existing "$SOURCE_DIR/Times_New_Roman.ttf" "$SOURCE_DIR/times.ttf")" \
  "$(first_existing "$SOURCE_DIR/Times_New_Roman_Bold.ttf" "$SOURCE_DIR/timesbd.ttf")" \
  "$(first_existing "$SOURCE_DIR/Times_New_Roman_Italic.ttf" "$SOURCE_DIR/timesi.ttf")" \
  "$(first_existing "$SOURCE_DIR/Times_New_Roman_Bold_Italic.ttf" "$SOURCE_DIR/timesbi.ttf")"

add_family "Courier New" \
  "$(first_existing "$SOURCE_DIR/Courier_New.ttf" "$SOURCE_DIR/cour.ttf")" \
  "$(first_existing "$SOURCE_DIR/Courier_New_Bold.ttf" "$SOURCE_DIR/courbd.ttf")" \
  "$(first_existing "$SOURCE_DIR/Courier_New_Italic.ttf" "$SOURCE_DIR/couri.ttf")" \
  "$(first_existing "$SOURCE_DIR/Courier_New_Bold_Italic.ttf" "$SOURCE_DIR/courbi.ttf")"

add_family "Verdana" \
  "$(first_existing "$SOURCE_DIR/Verdana.ttf" "$SOURCE_DIR/verdana.ttf")" \
  "$(first_existing "$SOURCE_DIR/Verdana_Bold.ttf" "$SOURCE_DIR/verdanab.ttf")" \
  "$(first_existing "$SOURCE_DIR/Verdana_Italic.ttf" "$SOURCE_DIR/verdanai.ttf")" \
  "$(first_existing "$SOURCE_DIR/Verdana_Bold_Italic.ttf" "$SOURCE_DIR/verdanaz.ttf")"

add_family "Georgia" \
  "$(first_existing "$SOURCE_DIR/Georgia.ttf" "$SOURCE_DIR/georgia.ttf")" \
  "$(first_existing "$SOURCE_DIR/Georgia_Bold.ttf" "$SOURCE_DIR/georgiab.ttf")" \
  "$(first_existing "$SOURCE_DIR/Georgia_Italic.ttf" "$SOURCE_DIR/georgiai.ttf")" \
  "$(first_existing "$SOURCE_DIR/Georgia_Bold_Italic.ttf" "$SOURCE_DIR/georgiaz.ttf")"

add_family "Trebuchet MS" \
  "$(first_existing "$SOURCE_DIR/Trebuchet_MS.ttf" "$SOURCE_DIR/trebuc.ttf")" \
  "$(first_existing "$SOURCE_DIR/Trebuchet_MS_Bold.ttf" "$SOURCE_DIR/trebucbd.ttf")" \
  "$(first_existing "$SOURCE_DIR/Trebuchet_MS_Italic.ttf" "$SOURCE_DIR/trebucit.ttf")" \
  "$(first_existing "$SOURCE_DIR/Trebuchet_MS_Bold_Italic.ttf" "$SOURCE_DIR/trebucbi.ttf")"

add_family "Comic Sans MS" \
  "$(first_existing "$SOURCE_DIR/Comic_Sans_MS.ttf" "$SOURCE_DIR/comic.ttf")" \
  "$(first_existing "$SOURCE_DIR/Comic_Sans_MS_Bold.ttf" "$SOURCE_DIR/comicbd.ttf")" \
  "" \
  ""

add_family "Impact" \
  "$(first_existing "$SOURCE_DIR/Impact.ttf" "$SOURCE_DIR/impact.ttf")" \
  "" \
  "" \
  ""

add_family "Andale Mono" \
  "$(first_existing "$SOURCE_DIR/Andale_Mono.ttf" "$SOURCE_DIR/andalemo.ttf")" \
  "" \
  "" \
  ""

add_family "Webdings" \
  "$(first_existing "$SOURCE_DIR/Webdings.ttf" "$SOURCE_DIR/webdings.ttf")" \
  "" \
  "" \
  ""

echo "</fontFamilies>" >> "$TMP_DIR/fonts.xml"

cat > "$TMP_DIR/jasperreports_extension.properties" <<'EOF'
net.sf.jasperreports.extension.registry.factory.fonts=net.sf.jasperreports.engine.fonts.SimpleFontExtensionsRegistryFactory
net.sf.jasperreports.extension.simple.font.families.jasper-fonts=fonts/fonts.xml
EOF

# Build JAR structure
mkdir -p "$WORKDIR/jarroot/fonts"
cp "$TMP_DIR/fonts.xml" "$WORKDIR/jarroot/fonts/fonts.xml"
cp "$TMP_DIR/jasperreports_extension.properties" "$WORKDIR/jarroot/jasperreports_extension.properties"
cp "$FONT_DIR"/*.ttf "$WORKDIR/jarroot/fonts/" 2>/dev/null || true

(
  cd "$WORKDIR/jarroot"
  jar cf "$OUT_JAR" .
)

echo
echo "Fertig: $OUT_JAR"
echo "Arbeitsverzeichnis $WORKDIR wird entfernt."
echo "Inhalt prüfen mit:"
echo "  jar tf \"$OUT_JAR\""
