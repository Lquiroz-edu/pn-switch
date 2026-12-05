#!/bin/bash
# ci/compilar.sh <etiqueta oficial>
# El Peanuts oficial de esa etiqueta (github.com/igawa6/peanuts-native) + parche/joycon-vertical.patch → out/PeanutsVertical-<versión>.apk
# Firma con ~/.android/debug.keystore (el flujo la pone desde el secreto KEYSTORE_B64) y comprueba que la firma es la esperada (FIRMA_SHA256),
# para no publicar nunca un APK que no se pueda instalar encima (instalar con otra firma obligaría a desinstalar y se perderían las partidas).
# Si el parche ya no entra en la versión nueva, se para con código 2 sin compilar.
set -euo pipefail
TAG=$1
R=$(cd "$(dirname "$0")/.." && pwd); W="$R/work"
BASE=$(cat "$R/parche/base.txt")
git_ci() { git -c user.name=ci -c user.email=ci@localhost "$@"; }

rm -rf "$W"; mkdir -p "$W" "$R/out"
git init -q "$W/src"; cd "$W/src"
git remote add oficial https://github.com/igawa6/peanuts-native.git
git fetch -q --depth=1 oficial "refs/tags/$BASE:refs/tags/$BASE" "refs/tags/$TAG:refs/tags/$TAG"
git -c advice.detachedHead=false checkout -q "$BASE"
git_ci am -q "$R/parche/joycon-vertical.patch"
if [ "$TAG" != "$BASE" ]; then
    echo "== El parche: de $BASE a $TAG"
    if ! git_ci rebase -q --onto "$TAG" "$BASE"; then
        git rebase --abort || true
        echo "::error::La versión oficial $TAG cambió las mismas líneas que el parche: hay que ajustarlo a mano. No se publicó nada."
        exit 2
    fi
    git format-patch --stdout "$TAG"..HEAD > "$R/parche/joycon-vertical.patch"   # every commit of the patch
    echo "$TAG" > "$R/parche/base.txt"
fi

VER=${TAG#v}; VER=${VER%-*}                      # v0.1.9-1 -> 0.1.9
REL=${TAG##*-}; [[ $REL =~ ^[0-9]+$ ]] || REL=0  # v0.1.9-1 -> 1
IFS=. read -r MA MI PA <<< "$VER"
CODE=$((MA * 1000000 + MI * 10000 + PA * 100 + REL))   # always rising with the official version: installs over the one before

echo "== Stage desde el APK oficial de $TAG"
gh release download "$TAG" -R igawa6/peanuts-native -p '*.apk' -O "$W/oficial.apk"
mkdir -p "$W/stage/lib" "$W/stage/python" "$W/apkx"
unzip -q "$W/oficial.apk" 'lib/arm64-v8a/*' 'assets/pack/python.zip' 'assets/profiles/*' -d "$W/apkx"
cp "$W"/apkx/lib/arm64-v8a/*.so "$W/stage/lib/"   # build.gradle takes only the packer's libraries from here
unzip -q "$W/apkx/assets/pack/python.zip" -d "$W/stage/python"
GAMES=$(ls "$W"/apkx/assets/profiles/*.profile.bin | sed 's#.*/##; s#\.profile\.bin##' | paste -sd, -)

echo "== Compilando Peanuts Vertical $VER (versionCode $CODE)"
cd "$W/src/android/app"
echo "sdk.dir=$ANDROID_HOME" > local.properties
KS=${KEYSTORE:-$HOME/.android/debug.keystore}   # named explicitly: on GitHub's runner Gradle signed with a debug key of its own instead
test -s "$KS" || { echo "::error::No está la clave de firma $KS"; exit 1; }
./gradlew -q apk -PnxApp=peanuts -PnxAppId=peanutsvt "-PnxLabel=Peanuts Vertical" -PnxVersion="$VER" -PnxVersionCode="$CODE" \
    -PnxPackStage="$W/stage" -PnxGames="$GAMES" \
    -Pandroid.injected.signing.store.file="$KS" -Pandroid.injected.signing.store.password=android \
    -Pandroid.injected.signing.key.alias=androiddebugkey -Pandroid.injected.signing.key.password=android

C=build/intermediates/javac/release/compileReleaseJavaWithJavac/classes; AJ=$(ls "$ANDROID_HOME"/platforms/*/android.jar | sort -V | tail -1)
mkdir -p "$W/jt"; javac -d "$W/jt" -cp "$C:$AJ" src/jvmtest/java/dev/peanuts/CompanionStackJvmTest.java && java -cp "$W/jt:$C:$AJ" dev.peanuts.CompanionStackJvmTest

APK="$R/out/PeanutsVertical-$VER.apk"
cp out/nxnative-android-peanuts.apk "$APK"
SIGNER=$(ls "$ANDROID_HOME"/build-tools/*/apksigner | sort -V | tail -1)
GOT=$("$SIGNER" verify --print-certs "$APK" | sed -n 's/.*certificate SHA-256 digest: //p' | head -1)
if [ -n "${FIRMA_SHA256:-}" ] && [ "$GOT" != "$FIRMA_SHA256" ]; then
    echo "::error::Firma inesperada ($GOT): este APK no se instalaría encima. No se publica."
    exit 3
fi
echo "== $APK (firma $GOT)"
if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "ver=$VER" >> "$GITHUB_OUTPUT"; echo "apk=$APK" >> "$GITHUB_OUTPUT"; fi
