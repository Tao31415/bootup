package exporter

// Shell renders shell snippets for the fish configuration layer.
type Shell struct{}

// Export implements Exporter. TODO: implement.
func (Shell) Export() (string, error) {
	return "", errNotImplemented("exporter/shell")
}
