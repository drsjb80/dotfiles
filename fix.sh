#! /bin/bash
#! /bin/bash -x

# Install model: download the repo (see README.md: curl + tar into a temp
# directory) and run this script from there.  It (a) copies every file into
# the same place under ~ (backing up anything it replaces that differs),
# (b) points git at the global hooks in ~/.githooks, (c) applies desktop /
# terminal settings, and (d) copies browser userChrome.css into profiles.
# Files are copied, never hard-linked: a hard link silently splits apart
# when an editor rewrites the file.

# dconf watch /

shopt -s nullglob

# where this repo lives, so we can find files to copy regardless of checkout
# location (a temp download, ~/src/dotfiles, ...).
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Replaced files that differ from the new version are saved here first.
BACKUP_DIR="${HOME}/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

# install_file SOURCE DEST: copy SOURCE to DEST, backing up a different DEST.
function install_file () {
    local source="${1}"
    local dest="${2}"

    if [[ -e "${dest}" ]] && ! cmp -s "${source}" "${dest}"
    then
        local backup="${BACKUP_DIR}/${dest#"${HOME}"/}"
        mkdir -p "$(dirname "${backup}")"
        cp -p "${dest}" "${backup}"
        echo "backed up ${dest} -> ${backup}"
    fi

    mkdir -p "$(dirname "${dest}")"
    # Remove first so an old hard link is broken rather than written through.
    rm -f "${dest}"
    cp -p "${source}" "${dest}"
}

# Copy every file in the repo to the same relative path under ~, except the
# repo's own machinery (this script, the README, git metadata).
function DotFiles () {
    if [[ "${DOTFILES}" == "${HOME}" ]]
    then
        echo "running from ~ itself; nothing to copy"
        return 0
    fi

    local file
    while IFS= read -r -d '' file
    do
        file="${file#./}"
        case "${file}" in
            # .DS_Store is Finder clutter that appears in a working clone
            fix.sh|README.md|.gitignore|.git|.git/*|.DS_Store|*/.DS_Store) continue ;;
        esac
        install_file "${DOTFILES}/${file}" "${HOME}/${file}"
    done < <(cd "${DOTFILES}" && find . -path ./.git -prune -o -type f -print0)
}

# Every repo uses the large-file pre-commit hook in ~/.githooks (copied
# there by DotFiles from .githooks/pre-commit).
function GitHooks () {
    command -v git > /dev/null 2>&1 || return 0
    git config --global core.hooksPath "${HOME}/.githooks"
}

# Is a gsettings schema installed?  Checks both fixed and relocatable schemas
# (the terminal Profile schema is relocatable and only appears in the latter).
# SCHEMAS is populated once by WMsettings.
function has_schema () {
    local s
    for s in "${SCHEMAS[@]}"; do [[ "$s" == "$1" ]] && return 0; done
    return 1
}

# gsettings set, but only when the schema exists, so each call is a silent
# no-op on a desktop that doesn't ship it (e.g. a labwc-only Raspberry Pi).
# Strips any :/relocatable/path/ suffix before checking.
function gset () {
    has_schema "${1%%:*}" && gsettings set "$@"
}

# X window manager etc. settings (Cinnamon / GNOME Terminal via gsettings)
function WMsettings () {
    command -v gsettings > /dev/null 2>&1 || return 0
    mapfile -t SCHEMAS < <(gsettings list-schemas 2>/dev/null; gsettings list-relocatable-schemas 2>/dev/null)

    # Solarized palette, standard 16-colour order (base/accent colours).
    PALETTE="['#073642', '#dc322f', '#859900', '#b58900', '#268bd2', '#d33682', '#2aa198', '#eee8d5', '#002b36', '#cb4b16', '#586e75', '#657b83', '#839496', '#6c71c4', '#93a1a1', '#fdf6e3']"
    A='org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:'

    # GNOME Terminal profiles: block cursor, Solarized light (base3 bg / base00
    # fg), an 80x44 window.
    if has_schema org.gnome.Terminal.ProfilesList
    then
        UUIDS=$(gsettings get org.gnome.Terminal.ProfilesList list | tr -d "',")
        # kinda 2-d array
        a=(cursor-blink-mode cursor-shape use-theme-colors background-color foreground-color palette default-size-columns default-size-rows)
        b=(off block false '#fdf6e3' '#657b83' "${PALETTE}" 80 44)
        for UUID in ${UUIDS}
        do
            length=${#a[@]}
            for (( i=0; i<length; i++ ))
            do
                gset "${A}${UUID}"/ "${a[$i]}" "${b[$i]}"
            done
        done
    fi

    gset org.gnome.desktop.interface cursor-blink false
    gset org.gnome.desktop.wm.preferences button-layout ":minimize,maximize,close"

    # Caps Lock becomes another Control key.
    gset org.gnome.desktop.input-sources xkb-options "['ctrl:nocaps']"

    WM=org.cinnamon.desktop.keybindings.wm
    a=( close minimize switch-to-workspace-right switch-to-workspace-left )
    b=( "['<Super>q']" "['<Super>m', '<Super>h']" "['<Super>Right']" "['<Super>Left']" )
    for (( i=0; i<${#a[@]}; i++ ))
    do
        gset "${WM}" "${a[$i]}" "${b[$i]}"
    done

    a=( auto-raise focus-mode )
    b=( "true" "sloppy" )
    WM=org.cinnamon.desktop.wm.preferences
    for (( i=0; i<${#a[@]}; i++ ))
    do
        gset "${WM}" "${a[$i]}" "${b[$i]}"
    done
}

# Raspberry Pi / labwc (Wayland) equivalents of the Cinnamon gsettings above.
# rc.xml (focus-follows-mouse, raise-on-focus, ...) is in the repo and is
# simply copied over ~/.config/labwc/rc.xml by DotFiles.  Here we only make
# Caps Lock another Control key in ~/.config/labwc/environment.  labwc uses
# the FIRST environment file it finds, so seed it from the system default to
# keep the distro's settings, then patch in place.  No-op unless labwc is
# installed; idempotent.
function LabwcSettings () {
    command -v labwc > /dev/null 2>&1 || return 0

    mkdir -p ~/.config/labwc

    # --- environment: Caps Lock -> Control ------------------------------------
    ENV=~/.config/labwc/environment
    if [[ ! -e ${ENV} && -e /etc/xdg/labwc/environment ]]
    then
        cp /etc/xdg/labwc/environment "${ENV}"
    fi
    touch "${ENV}"

    if grep -q '^XKB_DEFAULT_OPTIONS=.*ctrl:nocaps' "${ENV}"
    then
        echo "labwc caps-lock already set in ${ENV}"
    elif grep -q '^XKB_DEFAULT_OPTIONS=' "${ENV}"
    then
        # add to the existing comma-separated option list
        sed -i -E 's/^(XKB_DEFAULT_OPTIONS=.*)$/\1,ctrl:nocaps/' "${ENV}"
        echo "added ctrl:nocaps to XKB_DEFAULT_OPTIONS in ${ENV}"
    else
        echo 'XKB_DEFAULT_OPTIONS=ctrl:nocaps' >> "${ENV}"
        echo "set XKB_DEFAULT_OPTIONS=ctrl:nocaps in ${ENV}"
    fi
}

# macOS equivalents of WMsettings.
function MacSettings () {
    # Caps Lock becomes another Control key.  hidutil applies this for the
    # current login session; to make it survive reboots, install a LaunchAgent
    # that runs this same command at login.
    hidutil property --set \
        '{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x7000000E0}]}' \
        > /dev/null
}

# mozilla_pref NAME VALUE USERJS: set NAME to VALUE in the profile's user.js,
# which Firefox/Thunderbird read at every start (prefs.js is rewritten by the
# app on exit, so edits there can be lost).  VALUE is written as-is: pass
# true/false/numbers bare and strings with their own double quotes.
function mozilla_pref () {
    local name="${1}" value="${2}" userjs="${3}"
    touch "${userjs}"
    # drop any earlier setting of this pref, then add ours
    grep -v -F "\"${name}\"" "${userjs}" > "${userjs}.tmp"
    echo "user_pref(\"${name}\", ${value});" >> "${userjs}.tmp"
    mv "${userjs}.tmp" "${userjs}"
}

# Only touch real, existing profiles (a directory holding prefs.js): never
# create a Firefox or Thunderbird profile, or write into the non-profile
# entries (profiles.ini, Crash Reports, ...) that the globs below also match.
function userChrome () {
    local DIR USERJS
    for DIR in "${@}"
    do
        [[ -d "${DIR}" && -f "${DIR}/prefs.js" ]] || continue
        echo "${DIR}"

        USERJS="${DIR}/user.js"

        # load chrome/userChrome.css (needed for the taller theme header)
        mozilla_pref toolkit.legacyUserProfileCustomizations.stylesheets true "${USERJS}"
        # always-visible scrollbars rather than GTK overlay ones
        mozilla_pref widget.gtk.overlay-scrollbars.enabled false "${USERJS}"

        if [[ "${DIR}" =~ .*[Tt]hunderbird.* ]]
        then
            install_file "${DOTFILES}/TBuserChrome.css" "${DIR}/chrome/userChrome.css"
        else
            install_file "${DOTFILES}/userChrome.css" "${DIR}/chrome/userChrome.css"
            # Backspace does nothing (instead of going back a page)
            mozilla_pref browser.backspace_action 2 "${USERJS}"
        fi
    done
}

# CopyQ set up to work like Jumpcut: Shift+Alt+V pops up the recent clips at
# the mouse, picking one pastes it, and only plain text is kept.  This goes
# through the copyq CLI rather than copying copyq.conf, because a running
# CopyQ rewrites its config files on exit and they also hold per-machine state
# (window geometry, tabs).  Commands are matched by name, so re-running
# replaces them rather than adding duplicates, and other commands are kept.
# copyq's command line expands backslash escapes, so the script below must
# not contain any.
function CopyQSettings () {
    command -v copyq > /dev/null 2>&1 || return 0
    # the CopyQ server needs a desktop session to start in
    if [[ $(uname) == Linux && -z "${DISPLAY}" && -z "${WAYLAND_DISPLAY}" ]]
    then
        echo "no desktop session; skipping CopyQ settings"
        return 0
    fi

    # --start-server launches CopyQ first if it isn't already running
    copyq --start-server config maxitems 40 > /dev/null
    copyq config tray_items 15 > /dev/null
    copyq config tray_item_paste true > /dev/null
    copyq config tray_images false > /dev/null

    local import_commands='
        var path = str(arguments[1]);
        var file = new File(path);
        if (!file.openReadOnly()) throw "cannot read " + path;
        var wanted = importCommands(str(file.readAll()));
        file.close();
        var names = wanted.map(function (c) { return c.name; });
        var kept = commands().filter(function (c) { return -1 === names.indexOf(c.name); });
        setCommands(kept.concat(wanted));
    '
    copyq eval "${import_commands}" "${DOTFILES}/.config/copyq/dotfiles-commands.ini" &&
        echo "CopyQ: Jumpcut-style popup on Shift+Alt+V, plain text only, 40 clips"
}

# Nemo writes ~/.config/nemo/accels back out when it exits, so a running
# Nemo would overwrite the qView hotkey that DotFiles is about to install.
# Quit it first; it reads the new accels and actions the next time it opens.
function QuitNemo () {
    command -v nemo > /dev/null 2>&1 || return 0
    pgrep -x nemo > /dev/null 2>&1 || return 0
    echo "quitting Nemo so it picks up the new accels and actions"
    nemo -q
    sleep 1
}

if [[ $(uname) == Linux ]]
then
    QuitNemo
fi

DotFiles
GitHooks
CopyQSettings

# sigh, see: https://superuser.com/questions/1507251/firefox-has-two-default-profiles-default-release-and-default-which-one-sho
FF=("${HOME}"/.mozilla/firefox/* "${HOME}"/Library/Application\ Support/Firefox/Profiles/*)
userChrome "${FF[@]}"

TB=("${HOME}"/.thunderbird/* "${HOME}"/Library/Thunderbird/Profiles/*)
userChrome "${TB[@]}"

if [[ $(uname) == Linux ]]
then
    WMsettings
    LabwcSettings
elif [[ $(uname) == Darwin ]]
then
    MacSettings
fi

if [[ -d "${BACKUP_DIR}" ]]
then
    echo "Replaced files that had changed are saved in ${BACKUP_DIR}"
fi

# vim: wm=0
