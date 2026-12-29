# docker-jasperserver-ce

Docker-Images für **TIBCO JasperReports Server Community Edition 7.8.0** mit PostgreSQL.

Dieses Repository basiert auf [Robinyo/js-docker](https://github.com/Robinyo/js-docker)
und wurde überarbeitet:

* Download und Vorbereitung der JasperReports-Server-Distribution per Skript (`prepare_jasperserver.sh`)
* Aktuelle, gepflegte Base-Images (`tomcat:9.0-jdk11-temurin-jammy`, `eclipse-temurin:11-jdk-jammy`)
* Font-Extensions (Microsoft Core Fonts, Open Sans) werden direkt ins Image eingebacken
* `.gitattributes` schützt Binärdateien (JARs, TTFs, ZIPs) vor Zeilenende-Konvertierung durch Git

Es werden **zwei Images** gebaut:

| Image | Dockerfile | Zweck |
|---|---|---|
| `jasperserver-ce:7.8.0` | `Dockerfile` | Tomcat mit der JasperReports-Server-Webapp |
| `jasperserver-ce-init:7.8.0` | `Dockerfile-cmdline` | Init-/Cmdline-Container: legt Repository-Datenbank, Schema und Keystore an (buildomatic) |

Das produktive Deployment liegt im separaten Projekt **`jasperserver-ce-deploy`**
(docker-compose, `.env.example` als Vorlage für die lokale `.env` mit den Zugangsdaten).
Die `docker-compose.yml` in diesem Repo dient nur zum schnellen lokalen Test der
gebauten Images.

---

## Voraussetzungen

* Docker Engine mit Compose-Plugin (`docker compose`)
* Benötigte Pakete auf dem Build-Host:

```bash
sudo apt update
sudo apt install -y curl unzip

# Für den Font-Build (build-jasper-fonts.sh):
sudo apt install -y default-jdk ttf-mscorefonts-installer
```

Hinweise:

* `default-jdk` wird nur für das `jar`-Kommando des Font-Skripts gebraucht.
* `ttf-mscorefonts-installer` lädt die Microsoft Core Fonts (Arial, Times New Roman,
  Courier New, Verdana, Georgia, Trebuchet MS, Comic Sans MS, Impact, Andale Mono, Webdings)
  von SourceForge und installiert sie nach `/usr/share/fonts/truetype/msttcorefonts`.
  Bei der Installation muss die Microsoft-EULA bestätigt werden.

---

## Schnellstart: In 4 Schritten zu laufenden Containern

### 1. JasperReports-Server-Distribution vorbereiten

```bash
./prepare_jasperserver.sh
```

Das Skript

* lädt `TIB_js-jrs-cp_7.8.0_bin.zip` von SourceForge herunter
  (übersprungen, falls die Datei schon in `resources/` liegt),
* entpackt die Distribution nach `resources/jasperreports-server-cp-7.8.0-bin/`,
* entpackt zusätzlich `jasperserver.war` in das Verzeichnis `jasperserver/`
  (die Dockerfiles kopieren die Webapp als entpacktes Verzeichnis),
* kopiert `resources/resfactory.properties` nach `jasperserver/WEB-INF/classes/`
  (Workaround für [TIBCOSoftware/jasperreports-server-ce#15](https://github.com/TIBCOSoftware/jasperreports-server-ce/issues/15)),
* prüft abschließend, dass die Webapp-Struktur vollständig ist (`WEB-INF/web.xml`).

### 2. Microsoft-Font-Extension bauen

```bash
./assets/build-jasper-fonts.sh
```

Das Skript erzeugt aus den installierten MS Core Fonts die JasperReports-Font-Extension
**`assets/libs/jasper-fonts-1.0.0.jar`** (inkl. `fonts.xml` mit PDF-Einbettung und
Identity-H-Encoding). Das Arbeitsverzeichnis wird nach dem Lauf automatisch gelöscht;
übrig bleibt nur die JAR.

> **Wichtig:** Die JAR enthält lizenzpflichtige Microsoft-Schriften und wird deshalb
> **nicht** ins Git eingecheckt (siehe `.gitignore`). Sie muss auf jedem Build-Host
> einmal lokal erzeugt werden, **bevor** die Images gebaut werden.

Die mitgelieferte Open-Sans-Extension (`assets/libs/open-sans-fonts-extension.jar`,
Apache-2.0-lizenziert) liegt bereits im Repo und wird automatisch mit eingebaut.

### 3. Docker-Images bauen

```bash
docker build -t jasperserver-ce:7.8.0 -f Dockerfile .
docker build -t jasperserver-ce-init:7.8.0 -f Dockerfile-cmdline .
```

### 4. Stack starten

Zum lokalen Test direkt in diesem Repo (Ports 11001/11443, Credentials aus `jasper.env`):

```bash
docker compose up -d
docker compose logs -f jasperserver-init   # Datenbank-Initialisierung beobachten
```

Im Init-Log sollte u. a. erscheinen:

```
Initializing jasperserver repository database
... create-js-db ... init-js-db-ce ... import-minimal-ce ... BUILD SUCCESSFUL
```

Danach startet die Webapp (erster Start dauert 1–3 Minuten):

* URL: `http://localhost:11001/jasperserver`
* Login: `jasperadmin` / `jasperadmin` → **Passwort nach dem ersten Login ändern!**

### Produktives Deployment: `jasperserver-ce-deploy`

Für den produktiven Betrieb das separate Projekt **`jasperserver-ce-deploy`** verwenden:

```bash
cd ../jasperserver-ce-deploy
cp .env.example .env     # Vorlage kopieren und sichere Passwörter eintragen
docker compose up -d
docker compose logs -f jasperserver-init
```

Die `.env.example` enthält alle benötigten Variablen samt Hinweisen (z. B. warum
`POSTGRES_DB` nicht auf `jasperserver` gesetzt werden darf); die lokale `.env` mit
den echten Passwörtern ist dort per `.gitignore` ausgeschlossen. Der Stack läuft
auf den Standard-Ports 8080/8443.

---

## Wichtige Hinweise / Stolpersteine

### Keystore wird zwischen den Containern geteilt

Init- und Webapp-Container teilen sich das Volume `jasper_keystore`
(`.jrsks`/`.jrsksp`). Keystore und Datenbank gehören zusammen: Wird die Datenbank neu
aufgesetzt, muss auch das Keystore-Volume gelöscht werden (am einfachsten
`docker compose down -v` für einen kompletten Neustart).

### `POSTGRES_PASSWORD` wirkt nur bei der Erst-Initialisierung

Existiert bereits ein `pgdata`-Volume, ignoriert Postgres ein geändertes Passwort aus
der `.env`. Bei Auth-Fehlern (`password authentication failed`) entweder das Volume
löschen oder das Passwort per `ALTER USER` in der laufenden Datenbank ändern.

### Binärdateien und Git

Die `.gitattributes` markiert `*.jar`, `*.ttf`, `*.zip` u. a. als `binary`. Ohne diese
Markierung zerstört Gits Zeilenende-Normalisierung Binärdateien beim Checkout –
Symptome sind dann z. B. `ClassNotFoundException` trotz vorhandener JAR oder
`ZipException: invalid END header` beim Tomcat-Deployment. Verdächtige JARs lassen
sich mit `unzip -t <datei>.jar` prüfen.

---

## Verzeichnisstruktur (Auszug)

```
.
├── Dockerfile                     # Webapp-Image (Tomcat + JasperReports Server)
├── Dockerfile-cmdline             # Init-Image (buildomatic, DB-Anlage)
├── docker-compose.yml             # Beispiel-/Test-Compose für die gebauten Images
├── jasper.env                     # Umgebungsvariablen für den Test-Compose
├── prepare_jasperserver.sh        # Download + Vorbereitung der JRS-Distribution
├── assets/
│   ├── build-jasper-fonts.sh      # erzeugt jasper-fonts-1.0.0.jar aus MS Core Fonts
│   ├── fonts/open-sans/           # Open-Sans-TTFs (Apache 2.0)
│   └── libs/                      # Font-Extension-JARs → WEB-INF/lib im Image
├── resources/
│   ├── postgresql-42.2.16.jar     # PostgreSQL-JDBC-Treiber
│   ├── resfactory.properties      # Fix für Startup-Fehler (s. o.)
│   └── jasperreports-server-cp-7.8.0-bin/   # von prepare_jasperserver.sh erzeugt
└── scripts/                       # Entrypoints und Hilfsskripte der Container
```

---

## Support

Keine Gewährleistung, keine Support-Zusagen. Fragen zu JasperReports Server:
[Jaspersoft Community](https://community.jaspersoft.com).
