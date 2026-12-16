package main

import (
	"fmt"
	"os"
	"runtime"
)

const version = "1.0"

func main() {
	fmt.Println("pocket-app version", version)
	fmt.Println("built with", runtime.Version(), "for", runtime.GOOS+"/"+runtime.GOARCH)
	fmt.Println("running as user id", os.Getuid())
}
