pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Shared notification daemon + store. Wraps the single NotificationServer
// for the whole shell — both the per-screen popup toasts and the Shade's
// notification list bind to `notifications`, so there is exactly one
// source of truth (no divergence between "what popped up" and "what's
// in the list"). Popups auto-dismiss after `dismissSeconds`; critical
// notifications persist until acted on — see timeoutFor().
//
// `notifications` is a plain JS array of entry objects (newest-first),
// reassigned wholesale on each change — QML's ListModel doesn't reliably
// hold arbitrary QtObject references (e.g. the underlying `notification`),
// whereas a `var` array bound straight to a ListView/Repeater model works
// (same `property var entries` pattern as shade/DevicePicker.qml).
Singleton {
    id: root

    property var notifications: []

    signal popupRequested(var entry)

    // ── User preferences ─────────────────────────────────────────
    // Popup placement, auto-dismiss delay and the per-app mute list. These
    // are the Notifications section's controls, which previously wrote to
    // local properties that no popup or server ever consulted.
    FileView {
        id: prefsFile
        path: Quickshell.shellPath("notifications.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: prefs
            property string position: "top-center"   // top-center|top-right|bottom-right
            property real dismissSeconds: 3
            // App names the user has muted. Muted apps still land in the
            // list — only the popup is suppressed, matching how DND behaves.
            property var mutedApps: []
        }
    }

    readonly property string popupPosition: prefs.position
    readonly property real dismissSeconds: prefs.dismissSeconds
    readonly property var mutedApps: prefs.mutedApps || []

    // Every app that has sent a notification this session, so the permission
    // list can offer real apps instead of a hardcoded Firefox/Discord/Spotify.
    property var knownApps: []

    function setPosition(pos)   { prefs.position = pos; prefsFile.writeAdapter() }
    function setDismiss(secs)   { prefs.dismissSeconds = secs; prefsFile.writeAdapter() }

    function isMuted(appName) {
        return (prefs.mutedApps || []).indexOf(appName) >= 0
    }
    function setMuted(appName, muted) {
        const list = (prefs.mutedApps || []).slice()
        const i = list.indexOf(appName)
        if (muted && i < 0) list.push(appName)
        else if (!muted && i >= 0) list.splice(i, 1)
        prefs.mutedApps = list
        prefsFile.writeAdapter()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true

            const entry = {
                notification: notification,
                summary: notification.summary,
                body: notification.body,
                appName: notification.appName,
                appIcon: notification.appIcon,
                image: notification.image,
                urgency: notification.urgency,
                time: Date.now(),
                actions: notification.actions,
                hasInlineReply: notification.hasInlineReply,
                inlineReplyPlaceholder: notification.inlineReplyPlaceholder,
                read: false,
                expanded: false
            }

            notification.closed.connect(function(reason) {
                root._remove(entry)
            })

            root.notifications = [entry, ...root.notifications]

            if (root.knownApps.indexOf(entry.appName) < 0)
                root.knownApps = [...root.knownApps, entry.appName].sort()

            // A muted app is still recorded above and still appears in the
            // list; it just doesn't interrupt with a toast.
            if (!root.isMuted(entry.appName)) root.popupRequested(entry)
        }
    }

    function _remove(entry) {
        root.notifications = root.notifications.filter(e => e !== entry)
    }

    function _replace(entry, changes) {
        root.notifications = root.notifications.map(e => {
            if (e !== entry) return e
            return Object.assign({}, e, changes)
        })
    }

    // Auto-dismiss delay (ms). NotificationUrgency: Low=0, Normal=1,
    // Critical=2 (0 = no auto-dismiss). Critical notifications never
    // auto-dismiss — that is the entire meaning of the urgency level.
    // Low and Normal share the configured delay.
    function timeoutFor(urgency) {
        if (urgency === 2) return 0
        return root.dismissSeconds * 1000
    }

    function dismiss(entry) {
        entry.notification.dismiss()
    }

    function invokeAction(entry, action) {
        action.invoke()
    }

    // Open a notification: run its default action (usually focuses the app),
    // then clear it.
    function activate(entry) {
        const d = entry.actions.find(a => a.identifier === "default")
        if (d) d.invoke()
        entry.notification.dismiss()
    }

    // Control Center runs as its own process and can't see this server's
    // notifications, so it reads and acts on them over IPC
    // (services/RemoteNotifications.qml).
    function _byId(id) { return root.notifications.find(e => e.notification.id === id) }
    IpcHandler {
        target: "notifications"
        function list(): string {
            return JSON.stringify(root.notifications.slice(0, 30).map(e => ({
                id: e.notification.id, appName: e.appName, summary: e.summary,
                body: e.body, time: e.time, urgency: e.urgency
            })))
        }
        function dismiss(id: int): void { const e = root._byId(id); if (e) root.dismiss(e) }
        function activate(id: int): void { const e = root._byId(id); if (e) root.activate(e) }
        function clear(): void { root.clearAll() }
    }

    function sendInlineReply(entry, text) {
        if (text.length > 0)
            entry.notification.sendInlineReply(text)
    }

    function markRead(entry) {
        if (!entry.read) _replace(entry, { read: true })
    }

    function setExpanded(entry, value) {
        _replace(entry, { expanded: value, read: true })
    }

    function clearAll() {
        // Snapshot first — dismiss() triggers closed() → _remove() synchronously,
        // which would otherwise mutate the array mid-iteration.
        const snapshot = root.notifications.slice()
        for (const entry of snapshot)
            entry.notification.dismiss()
    }
}
