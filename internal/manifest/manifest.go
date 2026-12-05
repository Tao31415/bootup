// Package manifest tracks installed tool state in ~/.local/state/bootup/manifest.json.
// TODO: implement atomic writes with 0600 permissions (docs/TOOLCHAIN.md §5.5.4).
package manifest

import "errors"

// Entry is the recorded state of one installed tool.
type Entry struct {
	Name      string
	Channel   string
	Version   string
	Path      string
	NeedsSudo bool
	Installed string // RFC3339
}

// Load reads the manifest from disk.
// TODO: return an empty manifest when the file does not exist.
func Load() ([]Entry, error) {
	return nil, errors.New("manifest: not implemented")
}

// Save writes the manifest to disk.
// TODO: implement atomic write with 0600 permissions.
func Save(entries []Entry) error {
	return errors.New("manifest: not implemented")
}
