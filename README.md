# Tunwisp for KDE

A Plasma 6 applet for the [Tunwisp VPN service](https://github.com/Kommynct/tunwisp). Connect to a PIA location, view or change the system kill switch, and set routes and locations for native and Flatpak apps.

## Install

1. Install Tunwisp's NixOS module and authorize your Plasma account. Its `tunwisp` command must be on your Plasma session's PATH.
2. Run `./install.sh` as your Plasma user. The installer uses `kpackagetool6`, `kdialog`, and `jq`.
3. In Plasma’s **Add Widgets** menu, add **Tunwisp for KDE**. The applet retains its existing Plasma package ID so a previous widget can upgrade in place.
4. In the applet, use **PIA Credentials…** to save a login if needed. Tunwisp for KDE and [Tunwisp for Walker](https://github.com/Kommynct/tunwisp-for-walker) share the same settings.

If you used the KDE WireGuard Applet's separate VPN backend, follow its migration instructions before adopting Tunwisp. The installer only manages the Plasma widget. The new applet uses Tunwisp's NixOS service and API.

## App routing and diagnostics

Close a running app before changing its route in Plasma. For a VPN-only app, select **Follow system VPN**, **Optimal**, or a specific VPN location.

For a native app that starts another native app, use a Tunwisp core with `services.tunwisp.managedNativeChildren` support and configure the executable mapping in NixOS. Set each app’s route separately in Plasma and restart the parent. The core applies the child’s saved route to the configured command and executable paths.

Run `tunwisp logs` for a compact incident report. Pass the incident ID from the applet to find that incident directly. The applet calls `tunwisp api 1` and sends credentials over standard input.

Forked from the [KDE WireGuard Applet](https://github.com/minkytown/KDE-Wireguard-applet).
