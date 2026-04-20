package main

import (
    "fmt"
    "net/http"
)

func main() {
    http.HandleFunc("/", func(res http.ResponseWriter, req *http.Request) {
        fmt.Fprintln(res, "Hello from a minimal container")
    })
    http.ListenAndServe(":8080", nil)
}
