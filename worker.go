// Run with go run worker.go. Both workers report their outcome before exit.
package main

import (
	"context"
	"fmt"
	"time"
)

func send(ctx context.Context, out chan<- int, done chan<- string) {
	select {
	case out <- 42:
		done <- "delivered"
	case <-ctx.Done():
		done <- "canceled"
	}
}

func check(receive bool, want string) {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	out := make(chan int)
	done := make(chan string, 1)
	go send(ctx, out, done)
	if receive {
		select {
		case v := <-out:
			if v != 42 {
				panic("wrong result")
			}
		case <-time.After(2 * time.Second):
			panic("missing result")
		}
	} else {
		cancel()
	}
	select {
	case status := <-done:
		if status != want {
			panic(status)
		}
		fmt.Println(status)
	case <-time.After(2 * time.Second):
		panic("worker did not report completion")
	}
}

func main() {
	check(true, "delivered")
	check(false, "canceled")
}
