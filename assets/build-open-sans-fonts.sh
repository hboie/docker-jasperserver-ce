#!/usr/bin/env bash
set -euo pipefail

# Baut die Open-Sans-Font-Extension für JasperReports Server
# aus den TTFs in assets/fonts/open-sans/.
# Ergebnis: assets/libs/open-sans-fonts-extension.jar
#
# Die TTFs kommen von https://fonts.google.com/specimen/Open+Sans
# (Apache License 2.0 – dürfen im Repo liegen).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

SOURCE_DIR="${1:-${SCRIPT_DIR}/fonts/open-sans}"
OUT_JAR="${2:-${SCRIPT_DIR}/libs/open-sans-fonts-extension.jar}"
WORKDIR="${SCRIPT_DIR}/open-sans-work"

cleanup() {
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

if ! command -v jar >/dev/null 2>&1; then
  echo "Fehler: 'jar' wurde nicht gefunden (JDK installieren)."
  exit 1
fi

if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "Fehler: Quellverzeichnis '$SOURCE_DIR' existiert nicht."
  exit 1
fi

# OUT_JAR als absoluten Pfad merken
mkdir -p "$(dirname "$OUT_JAR")"
OUT_JAR="$(cd "$(dirname "$OUT_JAR")" && pwd)/$(basename "$OUT_JAR")"

# Plausibilitätscheck: echte TTFs beginnen mit 0x00010000 oder "true"/"OTTO".
# Von Git zerstörte Binärdateien fallen hier sofort auf.
for f in "$SOURCE_DIR"/*.ttf; do
  magic="$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')"
  case "$magic" in
    00010000|74727565|4f54544f) ;;  # ttf / true / OTTO
    *)
      echo "Fehler: '$f' ist keine gültige TTF-Datei (Magic: $magic)."
      echo "Vermutlich von Git korrumpiert - bitte frisch von Google Fonts laden."
      exit 1
      ;;
  esac
done
echo "Alle TTFs in $SOURCE_DIR sind gültig."

rm -rf "$WORKDIR"
JARROOT="$WORKDIR/jarroot"
# Eigener Ressourcen-Pfad (nicht fonts/fonts.xml), damit es keine
# Klassenpfad-Kollision mit jasper-fonts-*.jar gibt.
FONT_PATH="openSansFonts"
mkdir -p "$JARROOT/$FONT_PATH"

cp "$SOURCE_DIR"/*.ttf "$JARROOT/$FONT_PATH/"

cat > "$JARROOT/$FONT_PATH/fonts.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<fontFamilies>
    <fontFamily name="Open Sans">
        <normal>$FONT_PATH/OpenSans-Regular.ttf</normal>
        <bold>$FONT_PATH/OpenSans-Bold.ttf</bold>
        <italic>$FONT_PATH/OpenSans-Italic.ttf</italic>
        <boldItalic>$FONT_PATH/OpenSans-BoldItalic.ttf</boldItalic>
        <pdfEmbedded>true</pdfEmbedded>
        <pdfEncoding>Identity-H</pdfEncoding>
    </fontFamily>
    <fontFamily name="Open Sans Light">
        <normal>$FONT_PATH/OpenSans-Light.ttf</normal>
        <italic>$FONT_PATH/OpenSans-LightItalic.ttf</italic>
        <pdfEmbedded>true</pdfEmbedded>
        <pdfEncoding>Identity-H</pdfEncoding>
    </fontFamily>
    <fontFamily name="Open Sans SemiBold">
        <normal>$FONT_PATH/OpenSans-SemiBold.ttf</normal>
        <italic>$FONT_PATH/OpenSans-SemiBoldItalic.ttf</italic>
        <pdfEmbedded>true</pdfEmbedded>
        <pdfEncoding>Identity-H</pdfEncoding>
    </fontFamily>
</fontFamilies>
EOF

cat > "$JARROOT/jasperreports_extension.properties" <<EOF
net.sf.jasperreports.extension.registry.factory.fonts=net.sf.jasperreports.engine.fonts.SimpleFontExtensionsRegistryFactory
net.sf.jasperreports.extension.simple.font.families.open-sans=$FONT_PATH/fonts.xml
EOF

(
  cd "$JARROOT"
  jar cf "$OUT_JAR" .
)

echo
echo "Fertig: $OUT_JAR"
echo "Inhalt prüfen mit:  jar tf \"$OUT_JAR\""
