package main

// zaneonCorePin is injected at build time by setup.dart via
// -ldflags "-X main.zaneonCorePin=zaneon-core-pin=<version>".
// setup.dart verifies the built artifact contains exactly one
// complete marker matching core/CORE_PIN.txt before packaging;
// a bare version string elsewhere in the binary does not count.
var zaneonCorePin = "zaneon-core-pin=unset"

// Referenced so the linker keeps the variable (and its injected
// value) in both the executable and the c-shared library builds.
var _ = zaneonCorePin
