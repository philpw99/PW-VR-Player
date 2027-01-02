# Privacy Policy for PW VR Player

**Effective Date:** January 1, 2027<br>
**Developer:** PW Soft (Philip Wang)  
**Application:** PW VR Player (`com.pwplayer.vr`) — Meta Quest, Pico, Android XR & Windows OpenXR

---

## 1. Summary

**PW VR Player** respects your privacy. The developer does **not** collect personal information, usage analytics, advertising identifiers, or telemetry. Network features communicate with the services you choose. There are no ads, no third-party analytics SDKs, and no developer-operated backend servers.

---

## 2. Information & Permissions Used Locally on Your Device

PW VR Player uses the following permissions and settings to browse and play media:

- **Local Media Storage (`READ_MEDIA_VIDEO`, `READ_MEDIA_IMAGES`, `READ_EXTERNAL_STORAGE`):**  
  Used solely to browse and display videos, `.jpg`/`.png` images, and subtitle files stored locally on your headset or PC. Your files are never uploaded or transmitted to the developer or any third party.
- **Network & Wi-Fi Multicast (`INTERNET`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`):**  
  Used solely to connect directly to media sources you explicitly choose—including local network **SMB2/SMB3** shares, **DLNA** media servers discovered on your LAN, **Jellyfin**, **Emby** and **Plex** services, direct **Stream URLs**, and websites you navigate to in the built-in **WebView** browser.
- **On-Device Settings & Saved Server Credentials:**  
  Playback preferences (projection, stereo mode, subtitles, language, UI layout), recent URL history, and any optional SMB or Jellyfin server addresses and login credentials you choose to enter are stored **exclusively in private local storage on your device**. These values are transmitted only to the specific local or remote server you connect to—never to the developer.
- **XR, Hand Tracking & Passthrough (`HAND_TRACKING`, `PASSTHROUGH`, `RENDER_MODEL`):**  
  Hand-tracking poses, controller poses, and passthrough video feeds are processed exclusively in real time on-device by Meta Horizon OS / OpenXR for UI interaction and viewing. PW VR Player **never** captures, records, stores, or transmits camera images, passthrough feeds, eye-tracking data, or hand/biometric data.

---

## 3. Third-Party Services & Built-In WebView

Media servers and websites you visit operate under their own privacy policies. Android WebView and Microsoft Edge WebView2 may retain browser data such as cookies and website sign-ins on your device. PW VR Player does not forward browsing data to the developer.

**Optional Plex integration:** Connecting Plex uses a PIN and a randomly generated client identifier saved locally. PW VR Player contacts Plex to authorize your session and discover your servers. With native playback enabled, it recognizes supported Play actions in Plex Web, requests media from the selected Plex server, and reports playback state and progress to that server. Native authorization tokens are held in memory for the session. Disconnecting the player does not sign you out of Plex Web.

---

## 4. Data Retention & Deletion

To remove local settings, history, saved server credentials, and browser data:

- On standalone headsets, clear app storage in system settings or uninstall PW VR Player.
- On Windows, close PW VR Player and remove its Godot user data directory and the WebView2 profile under `%LOCALAPPDATA%\PW VR Player\WebView2`.

Clearing local data does not remove activity recorded by third-party services. Use the relevant account or server settings to manage that data.

---

## 5. Children's Privacy

PW VR Player does not knowingly collect any personal data from anyone, including children under the age of 13 (or the applicable age of digital consent in your jurisdiction).

---

## 6. Changes to This Privacy Policy

We may update this Privacy Policy if app features or store requirements change. Any updates will be published on this page with an updated effective date.

---

## 7. Contact

If you have any questions or privacy requests regarding PW VR Player, please contact the developer via the project's GitHub repository:

- **GitHub:** https://github.com/philpw99/PW-VR-Player/issues
