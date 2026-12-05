package exporter

// Brewfile renders a Homebrew Brewfile.
type Brewfile struct{}

// Export implements Exporter. TODO: implement.
func (Brewfile) Export() (string, error) {
	return "", errNotImplemented("exporter/brewfile")
}
