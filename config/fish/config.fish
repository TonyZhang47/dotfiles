if status is-interactive
    if not set -q FASTFETCH_RAN
        set -gx FASTFETCH_RAN 1
        fastfetch
        echo
    end
end

# Remove default greeting
set -g fish_greeting ""

# --- Syntax Highlighting ---
# Named colors follow kitty's wallpaper slots. Paths stay on the wallpaper's
# peach, redirects on its mauve, and statement ends on its yellow. Quotes stay
# the named yellow so a commit message cannot blend into the background.
# apply-app-theme.py rewrites the hex values when the wallpaper changes.
set -g fish_color_normal normal
set -g fish_color_command white --bold
set -g fish_color_param cd9b6f
set -g fish_color_valid_path --underline cd9b6f
set -g fish_color_keyword magenta
set -g fish_color_quote yellow
set -g fish_color_redirection e6b7d8
set -g fish_color_end c3aa55
set -g fish_color_operator brmagenta
set -g fish_color_escape e6b7d8
set -g fish_color_comment brblack
set -g fish_color_autosuggestion brblack
set -g fish_color_selection white --background=brblack
set -g fish_color_search_match black --background=green
set -g fish_color_error red

# --- Prompt ---
# Foreground and the muted wallpaper tone, the same pair the desktop uses.
function fish_prompt
    set -l git_branch (command git rev-parse --abbrev-ref HEAD 2>/dev/null)

    set_color white
    echo -n "┏━ "

    set_color -b white black
    echo -n " "(whoami)" "
    set_color -b brblack white
    echo -n ""

    set_color -b brblack black
    echo -n "   "(prompt_pwd)" "

    if test -n "$git_branch"
        set_color -b white brblack
        echo -n ""
        set_color -b white black
        echo -n "  $git_branch "
        set_color normal
        set_color white
        echo -n ""
    else
        set_color -b white brblack
        echo -n ""
        set_color -b white black
        echo -n " "(date +'%H:%M')" "
        set_color normal
        set_color white
        echo -n ""
    end

    echo
    set_color white
    echo -n "┗━ ❯ "
    set_color normal
end

function fish_right_prompt
end

# update-all saves the package list and the UKI that actually booted, then
# updates. It stops before cleaning the cache if a package step fails.
# Firmware is only listed. rollback-packages returns to the saved list.
function update-all
    set -l state_dir ~/.local/state/update-all
    mkdir -p $state_dir
    or return 1

    set -l manifest $state_dir/packages-(date +%Y%m%d-%H%M%S).txt
    echo "==> Recording installed packages"
    if not pacman -Q > $manifest
        echo "Could not record the package list. Nothing was updated."
        return 1
    end
    echo "    $manifest"

    echo "==> Saving the kernels that are on disk now"
    if not _update_all_save_kernels
        echo "Could not save the current kernels. Nothing was updated."
        rm -f $manifest
        return 1
    end

    echo "==> Updating official Arch packages"
    if not sudo pacman -Syu
        echo "pacman stopped. The package cache was not cleaned."
        echo "Package list: $manifest"
        echo "If this kernel will not boot, pick the previous entry in Limine."
        return 1
    end

    echo "==> Updating AUR packages"
    if not yay -Syu
        echo "yay stopped. Official packages are already updated, and the cache was not cleaned."
        echo "Package list: $manifest"
        echo "Run rollback-packages to return to that list."
        return 1
    end

    echo "==> Updating Flatpaks"
    if not flatpak update -y
        echo "flatpak stopped. The package cache was not cleaned."
        echo "Run rollback-packages to undo the Arch package updates."
        return 1
    end

    echo "==> Checking firmware. Nothing will be installed."
    fwupdmgr refresh
    set -l refresh_status $status
    fwupdmgr get-updates
    set -l updates_status $status
    if test $updates_status -eq 2
        echo "No firmware updates."
    else if test $refresh_status -ne 0 -o $updates_status -ne 0
        echo "The firmware check failed. Firmware was not installed."
    end
    echo "Run fwupdmgr update yourself when you want to install firmware."

    echo "==> Updating Cargo packages"
    if not cargo install-update -a
        echo "cargo stopped. The package cache was not cleaned."
        return 1
    end

    echo "==> Cleaning the package cache, keeping 3 versions of each package"
    if not paccache -rk3
        echo "paccache failed. The package list is still $manifest"
        return 1
    end

    set -l old (find $state_dir -name 'packages-*.txt' | sort)
    if test (count $old) -gt 12
        set -l extra (math (count $old) - 12)
        rm -f $old[1..$extra]
    end

    echo "==> System update complete."
    echo "If a package misbehaves, run rollback-packages."
    echo "If the new kernel will not boot, pick the previous entry in Limine."
end

function _update_all_save_kernels
    sudo sh -c '
running=$(uname -r)
dir=/boot/EFI/Linux
booted_saved=0
for name in arch-linux arch-linux-lts; do
    src="$dir/$name.efi"
    dst="$dir/$name-previous.efi"
    if [ -f "$dst" ] && grep -a -F -q -- "$running" "$dst"; then
        if [ ! -f "$src" ] || ! grep -a -F -q -- "$running" "$src"; then
            booted_saved=1
        fi
    fi
done
if [ "$booted_saved" -eq 1 ]; then
    echo "The running kernel is already the saved UKI. Saved kernels were left in place."
    exit 0
fi
saved=0
for name in arch-linux arch-linux-lts; do
    src="$dir/$name.efi"
    dst="$dir/$name-previous.efi"
    if [ ! -f "$src" ]; then
        echo "No $src to save."
        continue
    fi
    if ! cp -a "$src" "$dst"; then
        echo "Could not copy $src to $dst"
        exit 1
    fi
    echo "Saved $dst"
    saved=1
done
if [ "$saved" -eq 0 ]; then
    echo "No UKI was found under $dir."
    exit 1
fi
'
end

function rollback-packages
    set -l manifest $argv[1]
    if test -z "$manifest"
        set -l found (find ~/.local/state/update-all -name 'packages-*.txt' 2>/dev/null | sort)
        if test (count $found) -eq 0
            echo "No saved package list in ~/.local/state/update-all."
            return 1
        end
        set manifest $found[-1]
    end
    if not test -f "$manifest"
        echo "Package list not found: $manifest"
        return 1
    end

    echo "Using $manifest"
    set -l saved_names
    set -l files
    set -l missing
    while read -l name ver
        set -a saved_names $name
        set -l current (pacman -Q $name 2>/dev/null)
        if test "$current" = "$name $ver"
            continue
        end
        set -l matches (find /home/pacman-cache -maxdepth 1 -name "$name-$ver-*.pkg.tar.*" ! -name '*.sig' | sort)
        if test (count $matches) -eq 0
            set -a missing "$name $ver"
            continue
        end
        if test (count $matches) -gt 1
            echo "Several cache files for $name $ver; using $matches[-1]"
        end
        set -a files $matches[-1]
    end < $manifest

    if test (count $missing) -gt 0
        echo "These packages are not in /home/pacman-cache, so nothing was changed:"
        for item in $missing
            echo "  $item"
        end
        return 1
    end

    if test (count $files) -eq 0
        echo "Installed packages already match that list."
    else
        echo "Reinstalling "(count $files)" package(s) from the cache."
        sudo pacman -U $files
        or return 1
    end

    set -l added
    for line in (pacman -Q)
        set -l name (string split -f 1 ' ' -- $line)
        if not contains -- $name $saved_names
            set -a added $name
        end
    end
    if test (count $added) -gt 0
        echo "These were installed after that list and are still installed:"
        for name in $added
            echo "  $name"
        end
    end
end