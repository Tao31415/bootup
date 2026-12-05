package mirror

import "errors"

// Apt rewrites URIs in the Ubuntu deb822 file /etc/apt/sources.list.d/ubuntu.sources.
// TODO: handle multiple source files and mixed official/mirror entries (§1.8).
func Apt(provider Provider) error {
	return errors.New("mirror/apt: not implemented")
}
