// Package exporter renders tools.toml into other formats (docs/TOOLCHAIN.md §5.5.7).
// Exporters are read-only and must not produce side effects.
package exporter

import "errors"

func errNotImplemented(name string) error {
	return errors.New(name + ": not implemented")
}

// Exporter converts the tool manifest into a target format.
type Exporter interface {
	Export() (string, error)
}
