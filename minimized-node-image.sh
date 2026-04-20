#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
  echo "This script must be run as root"
  exit 1
fi

echo "Starting minimization of Ubuntu 24.04 LXD container..."

apt-get update
apt-get upgrade -y

echo "Removing unnecessary packages..."
apt-get remove --purge -y \
  snapd \
  cloud-init \
  accountsservice \
  apport \
  popularity-contest \
  ubuntu-release-upgrader-core \
  unattended-upgrades \
  telnet \
  rsyslog \
  man-db \
  manpages \
  vim \
  nano \
  less \
  bash-completion \
  command-not-found \
  friendly-recovery

apt-get autoremove -y
apt-get autoclean
apt-get clean

echo "Disabling unnecessary services..."
systemctl disable systemd-timesyncd
systemctl disable systemd-resolved
systemctl disable apt-daily.timer
systemctl disable apt-daily-upgrade.timer

echo "Configuring minimal shell..."
cat > /etc/profile.d/minimal.sh << 'EOF'
# Minimal shell configuration
PS1='\u@\h:\w\$ '
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
EOF

echo "Removing unnecessary user accounts..."
deluser --remove-home ubuntu >/dev/null 2>&1 || true

echo "Configuring read-only filesystem..."
cat > /etc/fstab << 'EOF'
# Minimal fstab for read-only root
tmpfs /tmp tmpfs nosuid,nodev 0 0
tmpfs /var/log tmpfs nosuid,nodev 0 0
tmpfs /var/tmp tmpfs nosuid,nodev 0 0
tmpfs /run tmpfs nosuid,nodev,mode=0755 0 0
/dev/root / ro,defaults 0 0
EOF

echo "Applying hardening configurations..."
echo '* hard core 0' >> /etc/security/limits.conf
echo 'kernel.modules_disabled=1' >> /etc/sysctl.conf
echo 'net.ipv6.conf.all.disable_ipv6=1' >> /etc/sysctl.conf
echo 'net.ipv4.conf.all.rp_filter=1' >> /etc/sysctl.conf
echo 'net.ipv4.conf.default.rp_filter=1' >> /etc/sysctl.conf
echo 'net.ipv4.icmp_echo_ignore_broadcasts=1' >> /etc/sysctl.conf

echo "Removing unnecessary files..."
rm -rf /var/cache/* /var/log/* /tmp/* /var/tmp/*
find /usr/share/doc -type f -delete
find /usr/share/man -type f -delete
find /usr/share/locale -type f -not -name 'en*' -delete

echo "Configuring minimal logging..."
mkdir -p /var/log
touch /var/log/syslog
chmod 640 /var/log/syslog

sysctl -p

cat > /etc/rc.local << 'EOF'
#!/bin/sh
mount -o remount,ro /
exit 0
EOF
chmod +x /etc/rc.local

echo "Minimization completed. Reboot the container to apply read-only filesystem."
