pragma Singleton
import Quickshell

// Where other programs' config lives, for the few sections that read or
// edit it. Files that belong to the shell itself use Quickshell.shellPath().
Singleton {
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string hypr: config + "/hypr"
    readonly property string wallpapers: config + "/backgrounds/"
}
