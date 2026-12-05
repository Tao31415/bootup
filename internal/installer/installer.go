// Package installer executes tool installation channels (docs/TOOLCHAIN.md §4, §5.5.5).
// Every installer must be idempotent and honor the global --dry-run flag.
package installer

import "errors"

// Channel is an installation channel chosen by the version gate.
type Channel string

const (
	ChannelPkg       Channel = "PKG_MANAGER"
	ChannelTarball   Channel = "UPSTREAM_TARBALL"
	ChannelScript    Channel = "INSTALL_SCRIPT"
	ChannelGit       Channel = "GIT_CLONE"
	ChannelVendorRepo Channel = "VENDOR_REPO"
)

// Install installs one tool via the given channel.
// TODO: implement dispatch once the gate returns a Result.
func Install(tool string, channel Channel) error {
	return errors.New("installer: not implemented")
}
