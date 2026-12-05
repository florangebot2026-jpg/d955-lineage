# LineageOS 15.1 for the LG G Flex D955 (unofficial, experimental)

Device tree from lge-devs (`android_device_lge_d955`, `lineage-15.1`) with fixes, a D955 kernel config derived from
the F340L one, and a GitHub Actions build adapted from YuchangJP/lgl23-lineage. The D955 runs a KitKat aboot, so
images are bumped (z-common's open_bump.py), not loki-patched.

Run the workflow with `target=recovery` first to test the recovery on the phone, then `target=full` for the ROM zip.
