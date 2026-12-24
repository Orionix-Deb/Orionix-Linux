import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: service

    readonly property string stateBase: {
        // Quickshell.env() can be undefined when the variable is unset, so
        // check for a real string and fall back to ~/.local/state.
        var base = Quickshell.env("XDG_STATE_HOME")
        if (base && String(base).length > 0) return String(base)
        return Quickshell.env("HOME") + "/.local/state"
    }
    readonly property string stateRoot: stateBase + "/quickshell-rise"
    readonly property string statePath: stateRoot + "/active-variant"
    readonly property string legacyStatePath: stateRoot + "/active-version"

    property string committedVariant: "v1"
    property string pendingVariant: ""
    property bool initialized: false
    property bool persistenceAvailable: false

    signal commitSucceeded(string variant)
    signal commitFailed(string variant)

    width: 0
    height: 0

    function normalize(value) {
        var candidate = String(value || "").trim().toLowerCase()
        return candidate === "v2" ? "v2" : "v1"
    }

    function loadState() {
        var current = String(activeVariantFile.text() || "").trim().toLowerCase()
        var legacy = String(legacyVersionFile.text() || "").trim().toLowerCase()

        if (current === "v1" || current === "v2")
            committedVariant = current
        else if (legacy === "v1" || legacy === "v2")
            committedVariant = legacy
        else
            committedVariant = "v1"

        initialized = true
    }

    function commit(variant) {
        var normalized = normalize(variant)
        if (!persistenceAvailable) {
            console.warn("[StateService] state directory is unavailable; keeping "
                         + normalized + " for this session only")
            commitFailed(normalized)
            return
        }

        pendingVariant = normalized
        stateWriter.command = ["sh", "-c",
            "mkdir -p \"$1\" && printf '%s\\n' \"$2\" > \"$1/active-variant\"",
            "orionix-state", stateRoot, normalized]
        stateWriter.running = true
    }

    // Written with a process, not FileView: a failed FileView write keeps the
    // pending text cached, so a retry with the same variant is skipped.
    Process {
        id: stateWriter
        running: false
        onExited: (exitCode) => {
            var target = service.pendingVariant
            if (target === "") return
            service.pendingVariant = ""
            if (exitCode === 0) {
                service.committedVariant = target
                service.commitSucceeded(target)
            } else {
                service.commitFailed(target)
            }
        }
    }

    Process {
        id: stateDirectoryCreator
        command: ["mkdir", "-p", service.stateRoot]
        running: true
        onExited: (exitCode) => {
            service.persistenceAvailable = exitCode === 0
            service.loadState()
        }
    }

    FileView {
        id: activeVariantFile
        path: service.statePath
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: legacyVersionFile
        path: service.legacyStatePath
        blockLoading: true
        printErrors: false
    }
}
