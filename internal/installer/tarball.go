package installer

import "errors"

// Tarball downloads and unpacks an upstream release asset.
// TODO: choose asset by arch, verify checksum, install to ~/.local/opt (§1.5).
func Tarball(tool, asset string) error {
	return errors.New("installer/tarball: not implemented")
}
