pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    readonly property string api: "tunwisp api 1 "
    property string actionError: ""
    property bool actionPending: false
    property string connectionStatus: "Checking status"
    property var locations: []
    property string catalogError: ""
    property string killSwitchStatus: "Checking"
    property string killSwitchError: ""
    property bool killSwitchPending: false
    property bool appsVisible: false
    property bool appsPending: false
    property var applications: []
    property var requiredApps: ({})
    property var excludedApps: ({})
    property var appRegions: ({})
    property bool exclusionsVisible: false
    property string appCatalogKey: ""
    property string appsError: ""
    readonly property bool disconnected: connectionStatus === "Disconnected"
    readonly property bool busy: actionPending || connectionStatus.startsWith("Connecting")
        || connectionStatus.startsWith("Checking")

    toolTipMainText: "Tunwisp for KDE"
    toolTipSubText: connectionStatus
    preferredRepresentation: compactRepresentation
    Layout.minimumWidth: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? 48 : -1
    Layout.preferredWidth: Layout.minimumWidth
    onExpandedChanged: () => {
        if (root.expanded)
            catalogSource.connectSource(api + "locations")
        else
            root.appsVisible = false
    }

    function reply(data) {
        const response = JSON.parse(data.stdout)
        if (response.ok && Number(data["exit code"]) === 0)
            return response.data
        const error = response.error
        if (error && error.message)
            throw new Error(error.message + (error.id ? " (incident " + error.id + ")" : ""))
        throw new Error("Tunwisp API is unavailable.")
    }

    function message(error, fallback) {
        return error instanceof SyntaxError ? fallback : error.message
    }

    function run(command) {
        if (actionPending)
            return
        actionError = ""
        actionPending = true
        launcher.connectSource(command)
    }

    function editCredentials() {
        const script = Qt.resolvedUrl("../code/login").toString()
        const path = decodeURIComponent(script.replace(/^file:\/\//, ""))
        run("bash '" + path.replace(/'/g, "'\\''") + "'")
    }

    function switchTo(region) {
        if (/^[a-zA-Z0-9_-]{1,64}$/.test(region))
            run(api + "connect " + region)
    }

    function appsRequest(command) {
        if (appsPending)
            return
        appsError = ""
        appsPending = true
        appsSource.connectSource(api + command)
    }

    function isAppId(id) {
        return /^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,199}\.desktop$/.test(id)
    }

    Plasma5Support.DataSource {
        id: appsSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            appsSource.disconnectSource(sourceName)
            try {
                const response = root.reply(data)
                if (Array.isArray(response)) {
                    const catalog = response.map(app => ({
                        id: app.id, name: app.name, icon: app.icon
                    }))
                    const key = JSON.stringify(catalog)
                    if (root.appCatalogKey !== key) {
                        root.appCatalogKey = key
                        root.applications = catalog
                    }
                    const requirements = {}
                    const exclusions = {}
                    const regions = {}
                    for (const app of response) {
                        requirements[app.id] = app.mode === "vpn"
                        exclusions[app.id] = app.mode === "direct"
                        regions[app.id] = app.region || "host"
                    }
                    root.requiredApps = requirements
                    root.excludedApps = exclusions
                    root.appRegions = regions
                } else {
                    root.appsPending = false
                    root.appsRequest("app-list")
                    return
                }
            } catch (error) {
                root.appsError = root.message(error, "Could not update app routing.")
            }
            root.appsPending = false
        }
    }

    Plasma5Support.DataSource {
        id: catalogSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            catalogSource.disconnectSource(sourceName)
            try {
                root.locations = [{id: "optimal", name: "Optimal", country: "Lowest latency"}]
                    .concat(root.reply(data))
                root.catalogError = ""
            } catch (error) {
                root.catalogError = root.message(error, "Location catalog is unavailable.")
            }
        }
    }

    Plasma5Support.DataSource {
        id: statusSource
        engine: "executable"
        connectedSources: [root.api + "status"]
        interval: 2500
        onNewData: (sourceName, data) => {
            try {
                const status = root.reply(data)
                const labels = {disconnected: "Disconnected", connected: "Connected",
                    connecting: "Connecting", reconnecting: "Reconnecting"}
                const label = labels[status.connection] || "Status unavailable"
                root.connectionStatus = label + (status.region ? " · " + status.region : "")
                root.killSwitchStatus = {on: "On", off: "Off", degraded: "Degraded"}[status.kill] || "Unavailable"
            } catch (error) {
                root.connectionStatus = "Status unavailable"
                root.killSwitchStatus = "Unavailable"
            }
        }
    }

    Plasma5Support.DataSource {
        id: launcher
        engine: "executable"
        onNewData: (sourceName, data) => {
            launcher.disconnectSource(sourceName)
            try {
                root.reply(data)
            } catch (error) {
                root.actionError = root.message(error, "Tunwisp action failed.")
            }
            root.actionPending = false
        }
    }

    Plasma5Support.DataSource {
        id: killSwitchCommand
        engine: "executable"
        onNewData: (sourceName, data) => {
            killSwitchCommand.disconnectSource(sourceName)
            try {
                const status = root.reply(data)
                root.killSwitchStatus = status.kill === "on" ? "On" : "Off"
            } catch (error) {
                root.killSwitchError = root.message(error, "Could not change the kill switch.")
            }
            root.killSwitchPending = false
        }
    }

    compactRepresentation: PlasmaComponents.Button {
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        text: "PIA"
        font.bold: !root.disconnected
        checkable: false
        Accessible.name: "Tunwisp for KDE"
        Accessible.description: root.connectionStatus
        onClicked: root.expanded = !root.expanded
    }

    fullRepresentation: Loader {
        id: representation
        readonly property Item content: item as Item
        readonly property AppList appPage: item as AppList
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredWidth: Kirigami.Units.gridUnit * 21
        Layout.minimumHeight: content ? Math.min(content.implicitHeight, Kirigami.Units.gridUnit * 18) : 0
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight
        sourceComponent: root.appsVisible ? appView : locationView
        onLoaded: {
            if (representation.appPage)
                Qt.callLater(representation.appPage.focusSearch)
        }
    }

    Component {
        id: locationView
        ColumnLayout {
            id: chooser

            readonly property string query: search.text.trim().toLowerCase()

            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: root.connectionStatus
                wrapMode: Text.Wrap
            }

            PlasmaComponents.Switch {
                Layout.fillWidth: true
                id: killToggle
                text: root.killSwitchStatus === "Unavailable" ? "System kill switch unavailable"
                    : root.killSwitchStatus === "Degraded" ? "System kill switch needs attention"
                    : "System kill switch"
                readonly property bool armed: root.killSwitchStatus === "On" || root.killSwitchStatus === "Degraded"
                checked: armed
                enabled: !root.killSwitchPending
                    && (armed || root.killSwitchStatus === "Off")
                onToggled: {
                    const action = checked ? "kill-on" : "kill-off"
                    checked = Qt.binding(() => killToggle.armed)
                    root.killSwitchError = ""
                    root.killSwitchPending = true
                    killSwitchCommand.connectSource(root.api + action)
                }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: root.killSwitchError.length > 0
                text: root.killSwitchError
                wrapMode: Text.Wrap
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: root.actionError.length > 0
                text: root.actionError
                wrapMode: Text.Wrap
            }

            PlasmaComponents.TextField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search countries or locations"
                Accessible.name: placeholderText
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: root.catalogError.length > 0
                text: root.catalogError
                wrapMode: Text.Wrap
            }

            ListView {
                id: regionList
                Layout.fillWidth: true
                Layout.minimumHeight: Kirigami.Units.gridUnit * 8
                Layout.preferredHeight: Kirigami.Units.gridUnit * 8
                Layout.maximumHeight: Kirigami.Units.gridUnit * 8
                enabled: !root.busy
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
                model: root.locations.filter(item => item.id === "optimal"
                    || [item.name, item.country, item.code].join(" ").toLowerCase().includes(chooser.query))
                delegate: PlasmaComponents.ItemDelegate {
                    required property var modelData
                    width: regionList.width
                    text: modelData.name + "  ·  " + modelData.country
                    onClicked: root.switchTo(modelData.id)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents.Button {
                    Layout.fillWidth: true
                    text: "App routing…"
                    onClicked: {
                        root.appsVisible = true
                        root.appsRequest("app-list")
                    }
                }
                PlasmaComponents.Button {
                    Layout.fillWidth: true
                    text: "Disconnect"
                    enabled: (!root.disconnected || root.killSwitchStatus === "On" || root.killSwitchStatus === "Degraded") && !root.busy
                        && root.connectionStatus !== "Status unavailable"
                    onClicked: root.run(root.api + "disconnect")
                }
                PlasmaComponents.Button {
                    Layout.fillWidth: true
                    text: "PIA Credentials…"
                    enabled: !root.busy
                    onClicked: root.editCredentials()
                }
            }
        }
    }

    Component {
        id: appView
        AppList {
            apps: root.applications
            vpnRequired: root.exclusionsVisible ? root.excludedApps : root.requiredApps
            excludedMode: root.exclusionsVisible
            regions: root.appRegions
            locations: [{id: "host", name: "Follow system VPN"}].concat(root.locations)
            pending: root.appsPending
            errorMessage: root.appsError
            onBackRequested: root.appsVisible = false
            onModeRequested: excluded => {
                root.exclusionsVisible = excluded
                root.appsError = ""
            }
            onRegionRequested: (appId, region) => {
                if (root.isAppId(appId) && /^[a-zA-Z0-9_-]{1,64}$/.test(region))
                    root.appsRequest("app-set " + appId + " vpn " + region)
            }
            onToggleRequested: (appId, required) => {
                if (root.isAppId(appId))
                    root.appsRequest("app-set " + appId + " "
                        + (required ? (root.exclusionsVisible ? "direct" : "vpn") : "default"))
            }
        }
    }
}
