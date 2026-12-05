package mirror

import "errors"

// Brew writes HOMEBREW_*_DOMAIN into ~/.config/fish/conf.d/mirror.fish.
// TODO: TUNA brew.git mirror returns 404 — do not offer it as a git remote (§1.7).
func Brew(provider Provider) error {
	return errors.New("mirror/brew: not implemented")
}
