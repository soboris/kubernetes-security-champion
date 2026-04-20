package main

import (
    "context"
    "fmt"

    metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
    "k8s.io/client-go/kubernetes"
    "k8s.io/client-go/rest"
)

func listPodsInMonitoredNamespaces(clientset *kubernetes.Clientset) error {
    namespaces, err := clientset.CoreV1().Namespaces().List(context.TODO(), metav1.ListOptions{
        LabelSelector: "monitoring=enabled",
    })
    if err != nil {
        return err
    }

    for _, ns := range namespaces.Items {
        pods, err := clientset.CoreV1().Pods(ns.Name).List(context.TODO(), metav1.ListOptions{})
        if err != nil {
            fmt.Printf("Error listing pods in %s: %v\n", ns.Name, err)
            continue
        }
        fmt.Printf("Namespace %s: %d pods\n", ns.Name, len(pods.Items))
    }

    return nil
}

func main() {
    config, err := rest.InClusterConfig()
    if err != nil {
        panic(err.Error())
    }

    clientset, err := kubernetes.NewForConfig(config)
    if err != nil {
        panic(err.Error())
    }

    if err := listPodsInMonitoredNamespaces(clientset); err != nil {
        panic(err.Error())
    }
}
