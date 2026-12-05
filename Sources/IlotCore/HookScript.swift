public enum HookScript {
  public static let fileName = "ilot-hook.sh"

  public static let source = #"""
    #!/bin/sh
    # Îlot : reçoit le JSON d'un hook Claude Code sur stdin et l'ajoute au spool, une ligne par évènement.
    # Ne doit jamais bloquer ni écrire sur stdout : la sortie d'un hook UserPromptSubmit est injectée dans le contexte.
    [ -n "$ILOT_BRIDGE" ] && exit 0
    dir="$HOME/Library/Application Support/Ilot"
    mkdir -p "$dir"
    # Horodatage à la milliseconde, indépendant de la locale : $EPOCHREALTIME utilise toujours le point (printf "%.3f" donnerait une virgule en fr_FR).
    ts=$(LC_ALL=C /bin/zsh -fc 'zmodload zsh/datetime; s=$EPOCHREALTIME; print -r -- ${s%%.*}.${${s#*.}[1,3]}' 2>/dev/null) || ts=$(date +%s)
    # Ajout atomique : les hooks tournent en parallèle et un simple >> peut entrelacer les lignes longues. lockf sérialise les écritures.
    append() { /usr/bin/lockf -k -t 3 "$dir/.lock" /bin/sh -c 'cat >> "$1"' sh "$dir/events.jsonl"; }
    if [ "$1" = "light" ]; then
      # PostToolUse : le JSON contient la sortie de l'outil et peut peser des mégaoctets. On ne garde que les identifiants.
      chunk=$( { head -c 65536; cat > /dev/null; } )
      field() { printf '%s' "$chunk" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/'; }
      id=$(field session_id)
      [ -n "$id" ] || exit 0
      extra=""
      agent=$(field agent_id); [ -n "$agent" ] && extra="$extra,\"agent_id\":\"$agent\""
      tool=$(field tool_name); [ -n "$tool" ] && extra="$extra,\"tool_name\":\"$tool\""
      printf '{"ts":%s,"payload":{"hook_event_name":"PostToolUse","session_id":"%s"%s}}\n' "$ts" "$id" "$extra" | append
      exit 0
    fi
    payload=$(tr -d '\n\r')
    [ -n "$payload" ] || exit 0
    printf '{"ts":%s,"payload":%s}\n' "$ts" "$payload" | append
    exit 0

    """#
}
