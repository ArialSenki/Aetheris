#include <security/pam_appl.h>
#include <security/pam_misc.h>
#include <unistd.h>
#include <pwd.h>
#include <locale.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/resource.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <limits.h>

static int stop(const char *msg) { fprintf(stderr,"Prueba cancelada. %s\n",msg);return 2; }
int main(int argc, char **argv){
    setlocale(LC_ALL,"");
    const struct rlimit zero={0,0};
    if(setrlimit(RLIMIT_CORE,&zero) || !getuid() || getuid()!=geteuid() || prctl(PR_GET_NO_NEW_PRIVS,0,0,0,0)!=0)
        return stop("Usa una terminal normal del escritorio, sin sudo.");
    struct passwd *p=getpwuid(getuid());
    if (!p || !p->pw_dir || p->pw_dir[0] != '/' || !p->pw_name ||
        !*p->pw_name || strchr(p->pw_name, '/') || !strcmp(p->pw_name, ".") ||
        !strcmp(p->pw_name, "..")) return stop("Cuenta inesperada.");
    char dir[PATH_MAX], policy[PATH_MAX], counter[PATH_MAX];
    int n = snprintf(dir, sizeof dir, "%s/.config/quickshell/aetheris/assets/pam.d", p->pw_dir);
    if (n < 0 || (size_t)n >= sizeof dir) return stop("Directorio no válido.");
    n = snprintf(policy, sizeof policy, "%s/passwd", dir);
    if (n < 0 || (size_t)n >= sizeof policy) return stop("Ruta PAM no válida.");
    n = snprintf(counter, sizeof counter, "/run/faillock/%s", p->pw_name);
    if (n < 0 || (size_t)n >= sizeof counter) return stop("Cuenta no válida.");
    struct stat s;
    if(stat(counter,&s)==0) {
        if(s.st_size!=0) return stop("Hay intentos anteriores. Revisa faillock y no vuelvas a probar por ahora.");
    } else if(errno!=ENOENT) return stop("No se pudo consultar el contador de fallos.");
    char *file=realpath(policy,NULL);
    if(!file || strcmp(file,policy) ||
       stat(file,&s) || s.st_uid!=getuid() || !S_ISREG(s.st_mode) || (s.st_mode&022)) return stop("La configuración de Aetheris ha cambiado.");
    free(file);
    int check=argc==2 && !strcmp(argv[1],"--comprobar");
    if(!check && (argc!=1 || !isatty(0) || !isatty(1) || !isatty(2))) return stop("Usa una terminal interactiva.");
    const struct pam_conv conv={misc_conv,NULL};
    pam_handle_t *pam=NULL;
    int r=pam_start_confdir("passwd",p->pw_name,&conv,dir,&pam);
    if(r!=PAM_SUCCESS)return stop("PAM no pudo iniciar la comprobación.");
    if(check){pam_end(pam,r);puts("Configuración PAM localizada. Sin intento de autenticación.");return 0;}
    puts("Prueba local de Aetheris. Un intento. Ctrl+C para cancelar antes de escribir.");
    fflush(stdout);
    r=pam_authenticate(pam,PAM_DISALLOW_NULL_AUTHTOK);
    if(r==PAM_SUCCESS) puts("Correcto. PAM ha aceptado tu contraseña con la configuración de Aetheris.");
    else fprintf(stderr,"PAM no confirmó el acceso (%d). No repitas la prueba. Revisa faillock.\n",r);
    pam_end(pam,r);
    return r==PAM_SUCCESS?0:1;
}
