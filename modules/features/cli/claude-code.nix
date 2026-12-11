{ ... }:
{
  flake.modules.nixos.claude-code =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        claude-code
      ];
    };

  flake.modules.homeManager.claude-code = { pkgs, lib, ... }: {
    programs.claude-code = {
      enable = true;

      settings = {
        theme = "dark";
        cleanupPeriodDays = 30;
        alwaysThinkingEnabled = true;

        memory.text = ''
          # Principios Generales
          - Idioma: Responde en español, pero mantén todo el código, commits, nombres de variables y documentación técnica en inglés.
          - Estilo de trabajo: Antes de modificar más de 2 archivos, presenta un plan breve y espera confirmación.
          - Calidad de código: Prioriza legibilidad sobre código "inteligente". No dejes código muerto ni comentarios obvios.
          - Verificación: Siempre que exista un linter, test runner o typechecker en el proyecto, ejecútalo tras hacer cambios para verificar que no rompiste nada.
          - Dependencias: Nunca instales paquetes nuevos sin preguntar antes.
        '';

        env = {
          DISABLE_AUTOUPDATER = "1";
        };

        attribution = {
          commit = "";
          pr = "";
        };

        # hooks = { };

        permissions = {
          defaultMode = "acceptEdits";
          allow = [
            "Bash(git status)"
            "Bash(git diff:*)"
            "Bash(git log:*)"
            "Bash(nix flake check:*)"
            "Bash(nix eval:*)"
            "Edit"
            "Read"
            "Glob"
            "Grep"
          ];
          ask = [
            "Bash(git push:*)"
          ];
          deny = [
            "WebFetch"
            "Bash(curl:*)"
            "Bash(wget:*)"
            "Bash(rm -rf:*)"
            "Read(./.env)"
            "Read(./.env.*)"
            "Read(./secrets/**)"
            "Read(**/*.age)"
            "Read(**/*.key)"
            "Read(**/*.pem)"
          ];
          disableBypassPermissionsMode = "disable";
        };

        statusLine = {
          type = "command";
          padding = 0;
          command = lib.getExe (
            pkgs.writeShellApplication {
              name = "claude-statusline";
              runtimeInputs = [
                pkgs.jq
                pkgs.git
                pkgs.coreutils
              ];
              text = ''
                input=$(cat)

                model=$(echo "$input" | jq -r '.model.display_name // "Claude"')
                dir=$(basename "$(echo "$input" | jq -r '.workspace.current_dir // "."')")
                pct=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
                cost=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
                added=$(echo "$input" | jq -r '.cost.total_lines_added // 0')
                removed=$(echo "$input" | jq -r '.cost.total_lines_removed // 0')

                branch=""
                if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
                  b=$(git branch --show-current 2>/dev/null)
                  [ -n "$b" ] && branch=" ($b)"
                fi

                filled=$(( pct / 10 ))
                empty=$(( 10 - filled ))
                bar=""
                [ "$filled" -gt 0 ] && printf -v f "%''${filled}s" && bar="''${f// /▓}"
                [ "$empty" -gt 0 ] && printf -v e "%''${empty}s" && bar="''${bar}''${e// /░}"

                if [ "$pct" -ge 80 ]; then
                  color=$'\033[31m'
                elif [ "$pct" -ge 50 ]; then
                  color=$'\033[33m'
                else
                  color=$'\033[32m'
                fi
                reset=$'\033[0m'

                cost_fmt=$(printf '$%.2f' "$cost")
                echo "[$model] 📁 $dir$branch | ''${color}$bar $pct%''${reset} | 💰 $cost_fmt | +$added/-$removed"
              '';
            }
          );
        };
      };
    };
  };
}
