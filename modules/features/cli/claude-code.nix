{ ... }:
{
  flake.modules.homeManager.claude-code = { pkgs, lib, ... }: {
    programs.claude-code = {
      enable = true;
      package = pkgs.unstable.claude-code;

      # mutableSettings = true;

      settings = {
        theme = "dark";
        cleanupPeriodDays = 30;
        editorMode = "vim";

        alwaysThinkingEnabled = true;

        effortLevel = "high";

        memory.text = ''
          # Principios Generales
          - Idioma: Responde en español, pero mantén todo el código, commits, nombres de variables y documentación técnica en inglés.
          - Estilo de trabajo: Antes de modificar más de 2 archivos, presenta un plan breve y espera confirmación.
          - Calidad de código: Prioriza legibilidad sobre código "inteligente". No dejes código muerto ni comentarios obvios.
          - Verificación: Siempre que exista un linter, test runner o typechecker en el proyecto, ejecútalo tras hacer cambios para verificar que no rompiste nada.
          - Dependencias: Nunca instales paquetes nuevos sin preguntar antes.
        '';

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
                pkgs.bash
                pkgs.jq
              ];
              text = ''
                export LC_ALL=C

                if ! command -v jq >/dev/null 2>&1; then
                  echo "statusline: jq not found"
                  exit 0
                fi

                fields=$(jq -r '
                    def floor_or_empty: if type == "number" then floor else "" end;
                    def round_or_empty: if type == "number" then round else "" end;
                    [ (.model.display_name // .model.id // ""),
                      (.effort.level // ""),
                      (if .fast_mode == true then "1" else "" end),
                      (.workspace.current_dir // .cwd // ""),
                      (.workspace.project_dir // .workspace.current_dir // .cwd // ""),
                      (.context_window.used_percentage | round_or_empty),
                      (.context_window.context_window_size | floor_or_empty),
                      (if .rate_limits then "1" else "" end),
                      (.rate_limits.five_hour.used_percentage | round_or_empty),
                      (.rate_limits.five_hour.resets_at | floor_or_empty),
                      (.rate_limits.seven_day.used_percentage | round_or_empty),
                      (.rate_limits.seven_day.resets_at | floor_or_empty)
                    ] | .[] | tostring' 2>/dev/null) || { echo "statusline: bad JSON"; exit 0; }

                {
                    IFS= read -r model;   IFS= read -r effort;   IFS= read -r fast;  IFS= read -r cwd
                    IFS= read -r proj
                    IFS= read -r ctx_pct; IFS= read -r ctx_size; IFS= read -r has_rl
                    IFS= read -r p5h; IFS= read -r reset5h; IFS= read -r p7d; IFS= read -r reset7d
                } <<< "$fields"

                sandbox=""
                sb_args=()
                for f in "$HOME/.claude/settings.json" \
                         ''${proj:+"$proj/.claude/settings.json" "$proj/.claude/settings.local.json"}; do
                    [[ -f $f ]] && sb_args+=(--rawfile "f''${#sb_args[@]}" "$f")
                done
                if (( ''${#sb_args[@]} )); then
                    sandbox=$(jq -rn "''${sb_args[@]}" '
                        reduce ($ARGS.named[] | try fromjson catch null | .sandbox.enabled? | booleans) as $v
                            (""; $v | tostring)' 2>/dev/null)
                fi
                case ''${CLAUDE_CODE_FORCE_SANDBOX:-} in
                    '''|0|[Ff]alse|FALSE|[Nn]o|NO|[Oo]ff|OFF) ;;
                    *) sandbox=true ;;
                esac

                reset=$'\e[0m'
                dim=$'\e[2m'
                bold=$'\e[1m'
                cyan=$'\e[36m'

                color() {
                    if (( $1 >= 90 )); then printf '%s' $'\e[31m'
                    elif (( $1 >= 70 )); then printf '%s' $'\e[33m'
                    else printf '%s' $'\e[32m'; fi
                }

                bar() {
                    local pct=$1 width=$2 filled s
                    filled=$(( pct * width / 100 ))
                    (( filled > width )) && filled=$width
                    (( filled < 0 )) && filled=0
                    printf -v s '%*s' "$filled" "";               printf '%s' "''${s// /#}"
                    printf -v s '%*s' "$(( width - filled ))" ""; printf '%s' "''${s// /-}"
                }

                fmt_tokens() {
                    local n=$1 tenths
                    if (( n >= 1000000 )); then
                        tenths=$(( (n + 50000) / 100000 ))
                        if (( tenths % 10 )); then printf '%d.%dM' $(( tenths / 10 )) $(( tenths % 10 ))
                        else printf '%dM' $(( tenths / 10 )); fi
                    else
                        printf '%dk' $(( (n + 500) / 1000 ))
                    fi
                }

                fmt_reset() {
                    local epoch=$1 now delta left
                    [[ -n $epoch && $epoch != 0 ]] || return 0
                    printf -v now '%(%s)T' -1
                    delta=$(( epoch - now ))
                    (( delta < 0 )) && delta=0
                    if (( delta >= 86400 )); then
                        left="$(( delta / 86400 ))d$(( delta % 86400 / 3600 ))h"
                    else
                        left="$(( delta / 3600 ))h$(( delta % 3600 / 60 ))m"
                    fi
                    printf ' %(%a %H:%M)T (%s)' "$epoch" "$left"
                }

                parts=()

                model_txt="$bold$model$reset"
                [[ -n $effort ]] && model_txt+="$dim/$effort$reset"
                [[ -n $fast ]] && model_txt+="$dim (fast)$reset"
                parts+=("$model_txt")

                if [[ -n $cwd ]]; then
                    if [[ -n $HOME && ( $cwd == "$HOME" || $cwd == "$HOME"/* ) ]]; then
                        cwd="~''${cwd#"$HOME"}"
                    fi
                    cwd_txt="$cyan$cwd$reset"
                    [[ $sandbox == true ]] && cwd_txt+="$dim (sandbox)$reset"
                    parts+=("$cwd_txt")
                fi

                if [[ -n $ctx_pct ]]; then
                    size=""
                    if [[ -n $ctx_size && $ctx_size != 0 ]]; then
                        size="$dim/$(fmt_tokens "$ctx_size")$reset"
                    fi
                    parts+=("ctx $(color "$ctx_pct")$(bar "$ctx_pct" 5) $ctx_pct%$reset$size")
                else
                    parts+=("''${dim}ctx --$reset")
                fi

                if [[ -n $has_rl ]]; then
                    if [[ -n $p5h ]]; then
                        parts+=("5h $(color "$p5h")$p5h%$reset$dim$(fmt_reset "$reset5h")$reset")
                    fi
                    if [[ -n $p7d ]]; then
                        parts+=("7d $(color "$p7d")$p7d%$reset$dim$(fmt_reset "$reset7d")$reset")
                    fi
                else
                    parts+=("''${dim}usage --$reset")
                fi

                out="''${parts[0]}"
                for p in "''${parts[@]:1}"; do out+=" $dim|$reset $p"; done
                printf '%s\n' "$out"
              '';
            }
          );
        };
      };
    };
  };
}
