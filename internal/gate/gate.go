// Package gate implements the version gate (docs/TOOLCHAIN.md §1.5).
// TODO: query repo candidate versions at runtime and compare with min_version
// from tools.toml — do NOT hard-code platform branches.
package gate

import "errors"

// Result records the installation channel chosen for a tool.
type Result struct {
	Tool    string
	Channel string // PKG_MANAGER | UPSTREAM_TARBALL | INSTALL_SCRIPT | VENDOR_REPO | FAIL
	Version string
}

// Resolve decides which installation channel to use for a tool on this host.
// Verified branches: neovim→tarball (apt 0.9.5), starship→install.sh (apt/COPR
// have no package), gh→vendor repo (universe too old).
func Resolve(tool string) (Result, error) {
	return Result{}, errors.New("gate: not implemented")
}
