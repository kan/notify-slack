// Release tools (goxz, gocredits). A module of their own, so they do not
// share a build list with notify-slack: in the root go.mod, minimal version
// selection lets a tool's dependencies raise the versions of the modules
// linked into the released binary (GoReleaser's did).
//
// Run them with `go tool -modfile=tools/release/go.mod <tool>` from the
// repository root. The go line follows the root go.mod.
module github.com/kan/notify-slack/tools/release

go 1.27.5

tool (
	github.com/Songmu/gocredits/cmd/gocredits
	github.com/Songmu/goxz/cmd/goxz
)

require (
	github.com/Songmu/gocredits v1.1.0 // indirect
	github.com/Songmu/goxz v0.13.0 // indirect
	golang.org/x/sync v0.25.0 // indirect
)
