// Command bootup bootstraps a cross-platform development environment.
//
// SKELETON ONLY: every subcommand is a placeholder. See docs/TOOLCHAIN.md §5.5
// for the planned architecture. Replace the stdlib dispatch with Cobra during
// implementation.
package main

import (
	"fmt"
	"os"
)

const usage = `bootup — bootstrap a development environment (skeleton)

Usage:
  bootup <command> [options]

Commands (all placeholders, not implemented):
  init        install the base toolchain
  sync        sync shared configuration
  doctor      check platform prerequisites (version gate)
  mirror      switch package-manager mirrors
  proxy       configure the proxy for fish
  secret      interactively store credentials
  export      export tools.toml to mise / Brewfile / shell
  help        show this help
`

func main() {
	if len(os.Args) < 2 {
		fmt.Print(usage)
		os.Exit(2)
	}

	cmd := os.Args[1]
	if cmd == "help" || cmd == "-h" || cmd == "--help" {
		fmt.Print(usage)
		return
	}

	switch cmd {
	case "init", "sync", "doctor", "mirror", "proxy", "secret", "export":
		fmt.Fprintf(os.Stderr, "bootup %s: placeholder — not implemented yet\n", cmd)
		os.Exit(1)
	default:
		fmt.Fprintf(os.Stderr, "bootup: unknown command %q (try 'bootup help')\n", cmd)
		os.Exit(2)
	}
}
