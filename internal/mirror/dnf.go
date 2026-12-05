package mirror

import "errors"

// Dnf switches Fedora repos.
// TODO: use `dnf config-manager setopt`; do NOT hand-edit override files.
// Fedora 45 moved distro repos to /usr/share/dnf5/repos.d (§1.6).
func Dnf(provider Provider) error {
	return errors.New("mirror/dnf: not implemented")
}
