# Diver 965

Analogový ciferník v potápěčském stylu pro Garmin Forerunner 965 (454 × 454, AMOLED).
Ukazuje čas, kroky a dnešní spálené kalorie (součet za den, jak ho počítají hodinky).
Značka na šestce je baterie: plná = celá značka, vybíjí se odshora (na náhledu 60 %).

![Náhled](preview.png)

## Rychlá instalace (Windows)

1. Stáhni `dist/diver965.prg`.
2. Připoj hodinky USB kabelem a odemkni je.
3. V Průzkumníku otevři **Tento počítač → Forerunner 965 → Internal Storage → GARMIN → Apps**.
4. Zkopíruj tam `diver965.prg` a počkej na dokončení.
5. Odpoj kabel. Na hodinkách podrž **UP** (levé prostřední tlačítko) → **Watch Face / Ciferník** → **Diver 965**.

Mac složku hodinek sám neukáže, je potřeba program pro MTP, např. OpenMTP. Cesta je stejná.

Když se místo ciferníku objeví ikona **IQ!**, soubor z `Apps` smaž a sestav si vlastní (níže).
Důvod chyby bývá v `GARMIN/Apps/LOGS/CIQ_LOG.YML`.

> `dist/diver965.prg` je sestavený s náhradním profilem zařízení napsaným podle veřejné dokumentace.
> Originální profil FR965 vydává Garmin až po přihlášení. V simulátoru FR965 ani na hodinkách zatím nebyl vyzkoušen.

## Vlastní sestavení (Windows)

1. **Java:** v příkazovém řádku zkus `java -version`. Když chybí, nainstaluj Temurin JDK 21 z adoptium.net.
2. **SDK:** z <https://developer.garmin.com/connect-iq/sdk/> stáhni SDK Manager, přihlas se účtem Garmin,
   nainstaluj nejnovější SDK a v záložce Devices zaškrtni **Forerunner 965**.
3. **VS Code:** nainstaluj rozšíření **Monkey C** od Garminu a otevři tuto složku.
4. **Klíč:** `Ctrl+Shift+P` → *Monkey C: Generate a Developer Key*. Klíč nikam nenahrávej.
5. **Simulátor:** klávesa `F5`. Always-on ověříš přes *File → View Screen Heat Map*.
6. **Soubor pro hodinky:** `Ctrl+Shift+P` → *Monkey C: Build for Device* → `fr965`. Pak pokračuj rychlou instalací.

## Technické údaje

| | |
|---|---|
| Limit paměti ciferníku | 131 072 B (dokumentace FR965) |
| Kód a data | asi 4 KB, statický číselník leží v grafické paměti |
| Always-on, nejhorší minuta z 12 hodin | 1,23 % pixelů, 0,55 % jasu (limit 10 % jasu) |
| Posun always-on | každou minutu, nejvýš 7 px |

Hodnoty always-on měří `tools/render.cjs`: spouští skutečný `DiverView.mc` nad plátnem 454 × 454.
Není to simulátor Garminu.

Písmo Barlow, licence SIL OFL 1.1 (`resources/fonts/OFL.txt`). Bitmapové fonty generuje `tools/make_fonts.py` v přesné velikosti.
