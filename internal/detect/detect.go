// Package detect identifies the host platform for bootup.
// TODO: OS family / distro / VERSION_ID / codename / arch / WSL / desktop session
// (docs/TOOLCHAIN.md §0 and §5.5.4). All three target platforms are measured in §1.6–1.8.
package detect

import "errors"

// Info describes a host platform. Fields are placeholders and will be finalized
// during implementation.
type Info struct {
	OS       string // darwin | linux
	Distro   string // ubuntu | fedora | ""
	Version  string // 24.04 | 45 | 27.0.1 | ""
	Codename string // noble | resolute | ""
	Arch     string // x86_64 | arm64
	IsWSL    bool
	Desktop  bool
}

// Detect returns platform information.
// TODO: implement via uname -s/-m, /etc/os-release and /proc/version.
func Detect() (Info, error) {
	return Info{}, errors.New("detect: not implemented")
}
