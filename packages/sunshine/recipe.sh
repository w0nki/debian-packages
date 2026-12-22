# shellcheck shell=bash
# sunshine — self-hosted game stream host for Moonlight
#
# MIRRORED, not built: Sunshine's own developers publish a Debian trixie .deb
# with every release. Building it ourselves needs the multi-GB CUDA toolkit and
# still pulls upstream's prebuilt FFmpeg, so it bought little extra trust for an
# hour-long build. Instead we download upstream's .deb from the GitHub release,
# check it against the SHA-256 GitHub records for that asset, smoke-test it, and
# publish it byte-for-byte unchanged. Upstream's own postinst sets the
# capabilities KMS capture needs, so they're reapplied on every upgrade.

pkgname=sunshine
upstream_git=https://github.com/LizardByte/Sunshine.git
homepage=https://app.lizardbyte.dev/Sunshine
summary="self-hosted game stream host for Moonlight"

prebuilt=true
arches=(amd64)
# fetch_github_release_deb parses the GitHub API with jq.
build_depends=(jq)

# Sunshine publishes frequent pre-releases with the same tag format as stable
# releases (vYYYY.MDD.HHMMSS), so the tag name can't tell them apart. Ask
# GitHub which release is marked "latest" instead; that skips pre-releases.
track=tags
tag_regex='^v[0-9]+\.[0-9]+\.[0-9]+$'
latest_ref() {
  command -v gh >/dev/null || die "sunshine: needs the gh CLI to find the latest stable release"
  gh api repos/LizardByte/Sunshine/releases/latest --jq .tag_name
}

# Upstream's version is the tag without the v, plus its own revision
# (e.g. 2026.1213.30823-1+debiantrixie). Older source builds from this repo
# (-0local1) don't count, so the first run replaces them with the mirror.
published_matches() {
  local v="$1" up
  up="$(version_from_tag "$2")"
  [[ "$v" == "$up"-* && "$v" != *"-0${VENDOR_TAG}"* ]]
}

# Upstream has used two asset names for the same package:
#   sunshine-debian-trixie-amd64.deb               (older releases)
#   sunshine_<ver>-1+debiantrixie_amd64.deb        (newer releases)
fetch_prebuilt() {
  fetch_github_release_deb LizardByte/Sunshine "$upstream_ref" \
    "^(sunshine-debian-${SUITE}-${arch}\.deb|sunshine_.+\+debian${SUITE}_${arch}\.deb)$" "$1"
}

# Runs after `apt install` of the .deb in a clean container.
smoke_test() {
  sunshine --version
  compgen -G '/usr/lib/systemd/user/*[Ss]unshine*.service' >/dev/null \
    || die "no Sunshine systemd user unit in the package"
  # Upstream's postinst grants the capabilities KMS capture needs. Some
  # containers don't allow setting them, so only warn here.
  getcap "$(readlink -f /usr/bin/sunshine)" | grep -q cap_sys_admin \
    || echo "warning: capabilities not set (normal in some containers)" >&2
}
