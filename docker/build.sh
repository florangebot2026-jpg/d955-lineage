#!/bin/bash
# Runs inside the container. /src = named volume (sources + out), /devicetree = this repo (read-only), /artifacts = output folder on the Mac.
# Usage: build.sh [sync|build|all] [full|recovery]
set -o pipefail
STEP="${1:-all}"; TARGET="${2:-full}"
cd /src
log() { echo "[$(date -u +%H:%M:%S)] $*"; }

if [ "$STEP" = sync ] || [ "$STEP" = all ]; then
  log "repo init/sync"
  [ -d .repo ] || repo init -u https://github.com/LineageOS/android.git -b lineage-15.1 --git-lfs --no-clone-bundle --depth=1 || exit 1
  mkdir -p .repo/local_manifests && cp /devicetree/local_manifests/d955.xml .repo/local_manifests/
  repo sync -c -j16 --force-sync --no-clone-bundle --no-tags || repo sync -c -j4 --force-sync --no-clone-bundle --no-tags || exit 1
  log "sync done"; df -h /src
fi

if [ "$STEP" = build ] || [ "$STEP" = all ]; then
  log "apply d955 tree and kernel fixes"
  mkdir -p device/lge && rm -rf device/lge/d955 && cp -a /devicetree/device/lge/d955 device/lge/
  K=kernel/lge/msm8974
  git -C "$K" checkout -q -- . 2>/dev/null
  cp /devicetree/kernel-configs/lineageos_d955_defconfig "$K/arch/arm/configs/"
  sed -i 's/^HOSTCFLAGS   = -Wall/HOSTCFLAGS   = -fcommon -Wall/' "$K/Makefile"
  printf '#!/bin/sh\nexec "$@"\n' > "$K/scripts/gcc-wrapper.py"; chmod +x "$K/scripts/gcc-wrapper.py"
  sed -i 's/^obj-\$(CONFIG_MACH_MSM8974_Z_OPEN_COM) += board-8974-z-open-com.o /obj-$(CONFIG_MACH_MSM8974_Z_OPEN_COM) += board-8974-z-kr.o /' \
    "$K/arch/arm/mach-msm/lge/8974-g2/Makefile"
  Z="$K/arch/arm/boot/dts/lge/msm8974-z"
  cp "$Z/msm8974-z-kr/msm8974-z-kr-camera.dtsi" "$Z/msm8974-z-open_com/msm8974-z-open_com-camera.dtsi"

  log "build $TARGET"
  export ALLOW_MISSING_DEPENDENCIES=true ANDROID_JAVA_HOME="$JAVA_HOME" USER=build
  export JACK_SERVER_VM_ARGUMENTS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx6g"
  ( while sleep 60; do echo "[mon] $(date -u +%H:%M) $(free -m | awk '/Mem:/{print "used="$3" avail="$7}') $(df -BG --output=avail /src | tail -1)"; done ) &
  MON=$!
  source build/envsetup.sh
  lunch lineage_d955-userdebug || exit 1
  # dex2oat aborts under Rosetta (it needs low-4GB mappings): skip host preopt, the phone compiles on first boot
  if [ "$TARGET" = full ]; then make -j"$(nproc)" WITH_DEXPREOPT=false bacon; else make -j"$(nproc)" recoveryimage bootimage; fi
  rc=$?; kill $MON
  log "make exit code: $rc"
  C=out/target/product/d955/obj/KERNEL_OBJ/.config
  [ -f "$C" ] && grep -E 'MACH_MSM8974_Z_(OPEN_COM|KR|LGU)=|DTS_TARGET' "$C"
  OUT=out/target/product/d955
  for f in boot.img recovery.img; do [ -f "$OUT/$f" ] && cp -v "$OUT/$f" /artifacts/; done
  cp -v "$OUT"/lineage-*.zip /artifacts/ 2>/dev/null
  (cd /artifacts && sha256sum * > SHA256SUMS 2>/dev/null; ls -l)
  exit $rc
fi
