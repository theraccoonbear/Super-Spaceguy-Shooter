# Sourced by tools/dev and tools/container/in/critic.sh: the one definition of what makes a
# speech tool binary (builds/speechtune, builds/voicerender) stale.
#
# Every one of those programs includes all of src/ and embeds SPEECH_COMMON_INPUTS. A tool adds the
# files only it embeds (voicerender embeds assets/config/speech.ini; speechtune reads it at run time,
# so it is not an input there).
SPEECH_COMMON_INPUTS=(
    src
    assets/speech_dict.txt
    assets/gametext.txt
    assets/gamevalues.ini
    assets/config/speech_formants.ini
)

# speech_stale <repo> <binary> <tool.bas> [extra input...]
# Prints the first input newer than <binary>, or <binary> itself (repo-relative) if it is missing.
# Prints nothing when the binary is up to date.
speech_stale() {
    local repo="$1" bin="$2" first
    shift 2
    if [ ! -x "$repo/$bin" ]; then
        echo "$bin"
        return
    fi
    (cd "$repo" && find "$@" "${SPEECH_COMMON_INPUTS[@]}" -type f \
        \( -name '*.bas' -o -name '*.bi' -o -name '*.txt' -o -name '*.ini' \) \
        -newer "$bin" -print -quit)
}
