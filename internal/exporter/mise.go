package exporter

// Mise renders a mise.toml-compatible tool list.
type Mise struct{}

// Export implements Exporter. TODO: implement.
func (Mise) Export() (string, error) {
	return "", errNotImplemented("exporter/mise")
}
