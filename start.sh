cd

cd ~/pacman

rm -rf build

meson setup build

cd build

ninja
sudo ninja install

sudo cp nova /usr/bin

sudo tee /etc/nova.conf << 'EOF'
[options]
RootDir     = /
DBPath      = /var/lib/nova/
CacheDir    = /var/cache/nova/pkg/
LogFile     = /var/log/nova.log
GPGDir      = /etc/nova.d/gnupg/
HoldPkg     = nova glibc
Architecture = auto
SigLevel    = Never

[core]
Server = https://mirror.yandex.ru/archlinux/$repo/os/$arch
Server = https://archlinux.mirrors.1gb.ru/$repo/os/$arch

[extra]
Server = https://mirror.yandex.ru/archlinux/$repo/os/$arch
Server = https://archlinux.mirrors.1gb.ru/$repo/os/$arch

[multilib]
Server = https://mirror.yandex.ru/archlinux/$repo/os/$arch
Server = https://archlinux.mirrors.1gb.ru/$repo/os/$arch
EOF

# Создать директории
sudo mkdir -p /var/lib/nova/sync
sudo mkdir -p /var/cache/nova/pkg
sudo mkdir -p /etc/nova.d/gnupg

# Обновить базу
sudo nova -Sy
