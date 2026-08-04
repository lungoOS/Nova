#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>

int check_and_build_aur(const char *pkgname) {
    char cmd[1024];
    char pkgpath[1024];
    struct stat st;
    const char *user = getenv("SUDO_USER");
    
    if (!user) {
        user = getenv("USER");
    }
    
    if (!user) {
        user = "nobody";
    }
    
    snprintf(cmd, sizeof(cmd), "curl -s \"https://aur.archlinux.org/rpc/?v=5&type=info&arg[]=%s\" | grep -q '\"resultcount\":1'", pkgname);
    
    if (system(cmd) == 0) {
        printf("\033[1;33m:: Package found in AUR. Building...\033[0m\n");
        
        snprintf(cmd, sizeof(cmd), "rm -rf /tmp/%s /tmp/%s.tar.gz", pkgname, pkgname);
        system(cmd);
        
        snprintf(cmd, sizeof(cmd), "cd /tmp && curl -s -O https://aur.archlinux.org/cgit/aur.git/snapshot/%s.tar.gz", pkgname);
        if (system(cmd) != 0) {
            fprintf(stderr, "error: Failed to download AUR package\n");
            return 1;
        }
        
        snprintf(cmd, sizeof(cmd), "cd /tmp && tar -xf %s.tar.gz", pkgname);
        if (system(cmd) != 0) {
            fprintf(stderr, "error: Failed to extract package\n");
            return 1;
        }
        
        snprintf(cmd, sizeof(cmd), "chown -R %s:%s /tmp/%s", user, user, pkgname);
        system(cmd);
        
        snprintf(pkgpath, sizeof(pkgpath), "/tmp/%s", pkgname);
        if (stat(pkgpath, &st) != 0) {
            fprintf(stderr, "error: Failed to extract package\n");
            return 1;
        }
        
        printf("\033[1;34m:: Building package as user: %s\033[0m\n", user);
        snprintf(cmd, sizeof(cmd), "su - %s -c 'cd /tmp/%s && makepkg -s --noconfirm'", user, pkgname);
        
        if (system(cmd) != 0) {
            fprintf(stderr, "error: Failed to build package\n");
            return 1;
        }
        
        printf("\033[1;34m:: Installing with nova...\033[0m\n");
        // Используем nova -U (как pacman -U)
        snprintf(cmd, sizeof(cmd), "cd /tmp/%s && sudo nova -U --noconfirm *.pkg.tar.zst", pkgname);
        
        int result = system(cmd);
        
        snprintf(cmd, sizeof(cmd), "rm -rf /tmp/%s /tmp/%s.tar.gz", pkgname, pkgname);
        system(cmd);
        
        return result;
    }
    
    return 1;
}