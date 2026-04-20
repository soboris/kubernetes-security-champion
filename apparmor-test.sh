sudo cp ubuntu-apparmor-profile /etc/apparmor.d/

# Reload custom AppArmor profile
sudo apparmor_parser -r /etc/apparmor.d/ubuntu-apparmor-profile

echo && echo "Checking AppArmor status for custom profile..."
sudo aa-status | grep ubuntu-apparmor-profile

# Reload the MicroK8s containerd profile
sudo apparmor_parser -r /var/lib/snapd/apparmor/profiles/snap.microk8s.daemon-containerd

sudo microk8s kubectl apply -f apparmor-test.yaml
sudo microk8s kubectl wait pod/apparmor-test-pod --namespace default \
  --for=condition=ready \
  --timeout=60s
sudo microk8s kubectl wait pod/no-apparmor-test-pod --namespace default \
  --for=condition=ready \
  --timeout=60s

echo && echo "Setting ASLR on node to 2..."
echo 2 | sudo tee /proc/sys/kernel/randomize_va_space

echo && echo "Printing ASLR setting on apparmor-test-pod before change..."
sudo microk8s kubectl exec apparmor-test-pod -- cat /proc/sys/kernel/randomize_va_space
echo && echo "Attempting to change ASLR setting on apparmor-test-pod..."
sudo microk8s kubectl exec apparmor-test-pod -- sh -c "echo 0 | tee /proc/sys/kernel/randomize_va_space"
echo && echo "Printing ASLR setting on apparmor-test-pod..."
sudo microk8s kubectl exec apparmor-test-pod -- cat /proc/sys/kernel/randomize_va_space

echo && echo "Printing ASLR setting on no-apparmor-test-pod before change..."
sudo microk8s kubectl exec no-apparmor-test-pod -- cat /proc/sys/kernel/randomize_va_space
echo && echo "Attempting to change ASLR setting on no-apparmor-test-pod..."
sudo microk8s kubectl exec no-apparmor-test-pod -- sh -c "echo 0 | tee /proc/sys/kernel/randomize_va_space"
echo && echo "Printing ASLR setting on no-apparmor-test-pod..."
sudo microk8s kubectl exec no-apparmor-test-pod -- cat /proc/sys/kernel/randomize_va_space
