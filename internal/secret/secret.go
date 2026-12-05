// Package secret handles interactive credential input (docs/TOOLCHAIN.md §4.9).
// HARD RULES: never echo input, write with 0600, redact from logs, never commit.
package secret

import "errors"

// Set stores a credential interactively.
// TODO: implement no-echo prompt, chmod 600, and log redaction.
func Set(key string) error {
	return errors.New("secret: not implemented")
}
