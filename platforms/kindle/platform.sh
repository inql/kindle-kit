# Sourced by a profile.sh: a jailbroken Kindle with KOReader already installed
# (KUAL or launchers). deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
KK_LABEL=Kindle                 # USB disk label
KK_KO_DIR=koreader              # KOReader folder on the device; plugins go in its plugins/
KK_BACKUP_SUBDIR=kindle-backups # ~/kindle-backups unless KK_BACKUP_DIR is set

kk_platform_preflight() { :; }

kk_platform_install() {
    # The Kindle home app crashes when a launcher stops the framework and leaves
    # a crash summary (.txt, .tgz, .sdr) in the library. The profile's backup
    # keeps the .txt.
    rm -rf "$K"/documents/KPPMainApp*_crash_*
}
