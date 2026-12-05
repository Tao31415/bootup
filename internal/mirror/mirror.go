// Package mirror switches package-manager mirrors (docs/TOOLCHAIN.md §3.4).
// Provider is chosen from tools.toml [providers]; default is ustc.
// Backends are split by package manager; all are placeholders for now.
package mirror

import "errors"

// Provider identifies a mirror site: ustc | tuna | nju.
type Provider string

// Switch applies a provider to the package manager detected on this host.
// TODO: dispatch to apt/dnf/brew based on detect.Info.
func Switch(provider Provider) error {
	return errors.New("mirror: not implemented")
}
