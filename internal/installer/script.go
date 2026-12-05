package installer

import "errors"

// Script runs an official install.sh (e.g. starship, mise).
// TODO: never pipe curl straight to sh without printing the URL first (§1.5).
func Script(tool, url string) error {
	return errors.New("installer/script: not implemented")
}
