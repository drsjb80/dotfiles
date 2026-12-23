#! /usr/bin/env bash
# Shell functions, split out of .bashrc.  Sourced by .bashrc for interactive
# shells.  Aliases live in .bash_aliases.

echo "Starting in $(basename "${BASH_SOURCE[0]}")"

# --- OS-specific helpers ------------------------------------------------------
# lshelper backs the ls/la/ll... aliases; o opens a file/dir in the GUI.
if [[ $(uname) == Darwin ]]; then
    function lshelper () {
        CLICOLOR_FORCE=1 /bin/ls -CFG "${@:1:1}" "${@:2}" | less -ERXF
    }
    function o () { open "${*:-.}" ; }
elif [[ $(uname) == Linux ]]; then
    function lshelper () {
        /bin/ls -CF --color=always "${@:1:1}" "${@:2}" | less -ERXF
    }
    function o () { xdg-open "${*:-.}" ; }
fi

# --- navigation ---------------------------------------------------------------
# auto-activate a ./venv when entering a directory that has one
function ifvenv () {
    if [ -e venv ]
    then
        echo "---- Virtual environment found, activating ----"
        # shellcheck source=/dev/null
        source venv/bin/activate
    fi
}

# "$*" lets `cd My Folder` work without quotes.  A bare `cd` must not pass
# "$*" (an empty string is not home), and a failed cd must stop here rather
# than list and venv-check the directory we are still in.
function cd () {
    if [[ $# == 0 ]]
    then
        builtin cd || return
    else
        builtin cd "$*" || return
    fi
    ifvenv
    lshelper .
}
function pd () {
    if [[ $# == 0 ]]
    then
        popd || return
    else
        pushd "$*" || return
        ifvenv
    fi
}

# --- git ----------------------------------------------------------------------
function gitadddirectory () {
    git rm --cached "$*"
    rm -rf "$*/.git"
    git add "$*"
    git commit -am "Adding $*"
    git push
}

function addcom () {
    for i in "$@"
    do
        echo "$i"
        git add "$i" && git commit -m 'initial' "$i"
    done
}

function git_delete_branch () {
    git branch -d "$1" && git push origin --delete "$1"
}

# --- text / case --------------------------------------------------------------
function tolower () { echo "$*" | tr '[:upper:]' '[:lower:]'; }
function toupper () { echo "$*" | tr '[:lower:]' '[:upper:]'; }
function best () { agrep -B "$@" /usr/share/dict/words; }

function shuf () {
    sort -R "$@" | head -n 1
}

# --- search -------------------------------------------------------------------
function deepgrep ()  { find . -type f -not -name '*\.svn*' -not -name '*,v' -exec grep -I "$*" '{}' ';' -print; }
function deepgrepi () { find . -type f -not -name '*\.svn*' -not -name '*,v' -exec grep -i -I "$*" '{}' ';' -print; }
function docxgrep () {
    for i in "${@:2}"
    do
        if unzip -p "$i" | sed -e 's/<[^>]\{1,\}>//g; s/[^[:print:]]\{1,\}//g' | grep "$1" > /dev/null
        then
            echo "$i"
        fi
    done
}

# --- files / archives ---------------------------------------------------------
function unzipper () {
    for i in "$@"
    do
        unzip "$i"
        rm "$i"
        touch "$i"
    done
}

function rmemptydir () { find "$*" -depth -type d -empty -print -a -exec rmdir '{}' ';' ; }

function zip () { command zip -r "$1".zip "$1" -x '*.git*'; }

# --- conversions --------------------------------------------------------------
function doc2pdf () {
    IFS=
    for i in "$@"
    do
        echo "$i"
        /Applications/LibreOffice.app/Contents/MacOS/soffice --headless --convert-to pdf "$i"
    done
}

# ## front, %% end
function m4a2mp3 () {
    for i in "$@"
    do
        ffmpeg -i "$i" "${i%%.m4a}.mp3"
    done
}

function md { showdown makehtml -i "$1" -o "${1%%.md}".html -c tables; }

# --- image info ---------------------------------------------------------------
function gifinfo () { giftopnm -verbose "$@" > /dev/null; }
function jpginfo () { djpeg -fast -gif "$@" | giftopnm -verbose > /dev/null; }

# Scale images to JPEG with macOS sips: half [percent%] <files...>
# The percent defaults to 50%. The result is written next to each file as
# <name>.jpg, or <name>-<percent>.jpg if that would overwrite the original.
function half () {
    local percent=50
    if [[ "${1:-}" =~ ^([0-9]+)%$ ]]
    then
        percent="${BASH_REMATCH[1]}"
        shift
    fi

    if [[ $# -eq 0 || "${percent}" -eq 0 ]]
    then
        echo "Usage: half [percent%] <files...>"
        echo "Example: half 50% *.heic"
        return 1
    fi

    local file width height longest pixels output
    for file in "$@"
    do
        if [[ ! -f "${file}" ]]
        then
            echo "✗ File not found: ${file}"
            continue
        fi

        # sips -Z wants the longest side in pixels, not a percentage.
        width=$(sips -g pixelWidth "${file}" 2>/dev/null | awk '/pixelWidth/ {print $2}')
        height=$(sips -g pixelHeight "${file}" 2>/dev/null | awk '/pixelHeight/ {print $2}')
        if [[ -z "${width}" || -z "${height}" ]]
        then
            echo "✗ Not an image sips can read: ${file}"
            continue
        fi
        longest=$(( width > height ? width : height ))
        pixels=$(( longest * percent / 100 ))
        (( pixels < 1 )) && pixels=1

        output="${file%.*}.jpg"
        if [[ "${output}" == "${file}" ]]
        then
            output="${file%.*}-${percent}.jpg"
        fi

        if sips -s format jpeg -Z "${pixels}" "${file}" --out "${output}" > /dev/null 2>&1
        then
            echo "✓ ${file} → ${output} (${percent}%, ${pixels}px)"
        else
            echo "✗ Failed: ${file}"
        fi
    done
}

# --- timers (bell when done) --------------------------------------------------
function timer   { (sleep $((60 * $*)); echo -ne \\a\\a\\a\\a) & }
function minutes { (sleep $((60 * $*)); echo -ne \\a\\a\\a\\a) & }
function seconds { (sleep "$@"; echo -ne \\a\\a\\a\\a) & }

# --- Claude Code --------------------------------------------------------------
# A bare `claude` continues this directory's last conversation, if there is
# one.  Anything with arguments (claude mcp, claude "fix this", ...) runs
# unchanged; `command claude` always starts a new conversation.
# Checking first beats `claude -c || claude`, which would start a second
# Claude whenever the first one exits with an error or Ctrl-C.
function claude () {
    local dir sessions
    dir="$(pwd -P)"
    # Claude Code keeps conversations in a folder named after the directory,
    # with everything but letters and digits replaced by "-"
    sessions="${HOME}/.claude/projects/${dir//[^a-zA-Z0-9]/-}"

    if [[ $# -eq 0 ]] && compgen -G "${sessions}/*.jsonl" > /dev/null
    then
        command claude --continue
    else
        command claude "$@"
    fi
}

# --- misc ---------------------------------------------------------------------
# what is listening on a TCP port: port 8080
function port () { lsof -nP -iTCP:"${1}" -sTCP:LISTEN 2> /dev/null ; }

function sc () {
    /Users/stevebeaty/src/schemacrawler-16.10.1-distribution/_schemacrawler/schemacrawler.sh --no-info --command=schema --database="$1" --info-level=standard --server=sqlite --output-format=png --output-file=schema.png
}

echo "Done with $(basename "${BASH_SOURCE[0]}")"

# vim: wm=0
