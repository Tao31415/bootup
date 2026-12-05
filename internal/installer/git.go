package installer

import "errors"

// Git clones a tool repository (e.g. LazyVim).
// TODO: use partial clone --filter=blob:none; requires git >= 2.19 (§1.5).
func Git(tool, repo, dest string) error {
	return errors.New("installer/git: not implemented")
}
