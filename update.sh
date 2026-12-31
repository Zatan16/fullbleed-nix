#!/usr/bin/env bash
# Bump package.nix to the latest GitHub release (including prereleases).
#
#   ./update.sh           # rewrite version, rev and source hash
#   ./update.sh --build   # ...and build the result
#   TAG=v0.5.0 ./update.sh         # resolve a specific release tag
#
# Needs: curl, git, jq, nix.
set -euo pipefail
cd "$(dirname "$0")"

repo="afomera/fullbleed"

if [[ -n "${TAG:-}" ]]; then
  tag="$TAG"
else
  # Upstream publishes beta prereleases, which GitHub's /releases/latest
  # endpoint skips. The list endpoint returns releases newest first, so take
  # the newest non-draft entry.
  tag=$(curl -fsSL "https://api.github.com/repos/$repo/releases?per_page=30" \
    | jq -r '[.[] | select(.draft == false)][0].tag_name // empty')
fi

if [[ -z "$tag" || "$tag" == "null" ]]; then
  echo "update.sh: could not resolve a release tag" >&2
  exit 1
fi

version=${tag#v}
asset="FullBleed-${version}-linux-x86_64.tar.gz"
url="https://github.com/$repo/releases/download/$tag/$asset"

# Dereference annotated tags; fall back to the tag ref for lightweight tags.
rev=$(git ls-remote --tags "https://github.com/$repo.git" "refs/tags/$tag^{}" | cut -f1)
[[ -z "$rev" ]] && rev=$(git ls-remote --tags "https://github.com/$repo.git" "refs/tags/$tag" | cut -f1)

if [[ -z "$rev" ]]; then
  echo "update.sh: could not resolve tag $tag" >&2
  exit 1
fi

# fetchurl hashes the release archive itself, so do not pass --unpack here.
hash=$(nix store prefetch-file --json "$url" | jq -r '.hash')

echo "tag:     $tag"
echo "version: $version"
echo "rev:     $rev"
echo "asset:   $asset"
echo "hash:    $hash"

sed -i -E \
  -e "s/^  version = \"[^\"]+\";/  version = \"$version\";/" \
  -e "s/^  rev = \"[a-f0-9]+\";/  rev = \"$rev\";/" \
  -e "s|^    hash = \"sha256-[^\"]+\";|    hash = \"$hash\";|" \
  package.nix

if [[ "${1:-}" == "--build" ]]; then
  nix build .# --no-link --print-out-paths
fi
