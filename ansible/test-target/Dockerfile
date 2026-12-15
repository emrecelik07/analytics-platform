# Ansible test hedefi: Docker içinde "boş" bir Ubuntu 24.04 sunucusu.
# Gerçek sunucudaki gibi systemd ile açılır, Ansible'a SSH ile bağlanılır.
# Role bu makinenin içine Docker Engine kuracağı için container --privileged çalışır (compose.yml).

# Resmi Ubuntu image'ı, tarih etiketiyle sabit
ARG UBUNTU_IMAGE=ubuntu:noble-20261120.1
FROM ${UBUNTU_IMAGE}

ARG SSH_USER=ansible
# Ansible'ın bağlanacağı açık anahtar (Makefile, kullanıcının ~/.ssh altındaki anahtardan verir)
ARG SSH_PUBLIC_KEY

ENV DEBIAN_FRONTEND=noninteractive \
    container=docker

# Boş bir Ubuntu sunucusunda da bulunan temel paketler: systemd, SSH sunucusu, sudo, python3
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      systemd systemd-sysv dbus openssh-server sudo python3 ca-certificates iproute2 \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# Container içinde anlamı olmayan systemd birimleri kapatılır; SSH açılışta başlar.
RUN systemctl mask \
      systemd-udevd.service systemd-udevd-kernel.socket systemd-udevd-control.socket \
      systemd-modules-load.service systemd-remount-fs.service \
      sys-kernel-config.mount sys-kernel-debug.mount sys-kernel-tracing.mount \
      getty.target console-getty.service \
 && systemctl disable ssh.socket \
 && systemctl enable ssh.service

# SSH: yalnız anahtarla giriş, root girişi kapalı
RUN printf '%s\n' 'PasswordAuthentication no' 'KbdInteractiveAuthentication no' 'PermitRootLogin no' \
      > /etc/ssh/sshd_config.d/10-test-target.conf

# Servis kullanıcısı: gerçek sunucuda Sistem Ekibi'nden istenen kullanıcı (SSH anahtarı + parolasız sudo)
RUN test -n "${SSH_PUBLIC_KEY}" || { echo "SSH_PUBLIC_KEY verilmedi (make target-up kullanin)"; exit 1; } \
 && useradd --create-home --shell /bin/bash "${SSH_USER}" \
 && install -d -m 0700 -o "${SSH_USER}" -g "${SSH_USER}" "/home/${SSH_USER}/.ssh" \
 && echo "${SSH_PUBLIC_KEY}" > "/home/${SSH_USER}/.ssh/authorized_keys" \
 && chown "${SSH_USER}:${SSH_USER}" "/home/${SSH_USER}/.ssh/authorized_keys" \
 && chmod 0600 "/home/${SSH_USER}/.ssh/authorized_keys" \
 && echo "${SSH_USER} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${SSH_USER}" \
 && chmod 0440 "/etc/sudoers.d/${SSH_USER}"

STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
