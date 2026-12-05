package installer

import "errors"

// Pkg installs via the host package manager (apt / dnf / brew).
// TODO: read package names from tools.toml `package.{deb,rpm,brew}` (§1.3).
func Pkg(tool, manager string) error {
	return errors.New("installer/pkg: not implemented")
}
