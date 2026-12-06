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
  if [ "${DEBUG_BOOT:-0}" = 1 ] && [ $rc = 0 ]; then
    # Bring-up only: boot-debug.img = boot.img with adb on from boot and unauthenticated
    log "debug boot image"
    H=out/host/linux-x86/bin
    sed -i 's/^ro.adb.secure=.*/ro.adb.secure=0/; s/^persist.sys.usb.config=.*/persist.sys.usb.config=mtp,adb/' $OUT/root/default.prop
    grep -E '^(ro.adb.secure|persist.sys.usb.config)=' $OUT/root/default.prop
    $H/mkbootfs -d $OUT/system $OUT/root | $H/minigzip > $OUT/ramdisk-debug.img
    CMD=$(python3 -c 'import sys;print(open(sys.argv[1],"rb").read()[64:576].split(b"\0")[0].decode())' $OUT/boot.img)
    $H/mkbootimg --kernel $OUT/kernel --ramdisk $OUT/ramdisk-debug.img --cmdline "$CMD" --base 0x00000000 --pagesize 2048 \
      --ramdisk_offset 0x05000000 --tags_offset 0x00000100 --dt $OUT/dt.img --output $OUT/boot-debug.img || exit 1
    python2 device/lge/z-common/releasetools/open_bump.py $OUT/boot-debug.img $OUT/boot-debug.img || exit 1
    cp -v $OUT/boot-debug.img /artifacts/
  fi
  for f in boot.img recovery.img; do [ -f "$OUT/$f" ] && cp -v "$OUT/$f" /artifacts/; done
  [ "$TARGET" = full ] && cp -v "$OUT"/lineage-*.zip /artifacts/ 2>/dev/null
  (cd /artifacts && sha256sum * > SHA256SUMS 2>/dev/null; ls -l)
  exit $rc
fi
