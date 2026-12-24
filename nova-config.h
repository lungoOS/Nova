/* Build defaults for Arch Linux, matching pacman 7.1.0. */
#define _GNU_SOURCE 1
#define PACKAGE "nova"
#define PACKAGE_VERSION "7.1.0"
#define HAVE_STRNDUP 1
#define HAVE_STRNLEN 1
#define HAVE_SWPRINTF 1
#define HAVE_TCFLUSH 1
#define HAVE_TERMIOS_H 1
#define ROOTDIR "/"
#define CONFFILE "/etc/pacman.conf"
#define DBPATH "/var/lib/pacman/"
#define LOGFILE "/var/log/pacman.log"
#define CACHEDIR "/var/cache/pacman/pkg/"
#define GPGDIR "/etc/pacman.d/gnupg/"
#define HOOKDIR "/etc/pacman.d/hooks/"
#define SYSHOOKDIR "/usr/share/libalpm/hooks/"
