# Privacy Policy for PW VR Player

**Effective Date:** December 29, 2026  
**Developer:** PW Soft (Philip Wang)  
**Application:** PW VR Player (`com.pwplayer.vr`) — Meta Quest & Windows OpenXR

---

## 1. Summary

**PW VR Player** respects your privacy. The application does **not** collect, store on external servers, sell, or share any personal information, usage analytics, advertising identifiers, or telemetry data. There are no ads, no third-party analytics SDKs, and no developer-operated backend servers.

---

## 2. Information & Permissions Used Locally on Your Device

All data accessed by PW VR Player is processed strictly on your device to provide core media-playback features:

- **Local Media Storage (`READ_MEDIA_VIDEO`, `READ_MEDIA_IMAGES`, `READ_EXTERNAL_STORAGE`):**  
  Used solely to browse and display videos, `.jpg`/`.png` images, and subtitle files stored locally on your headset or PC. Your files are never uploaded or transmitted to the developer or any third party.
- **Network & Wi-Fi Multicast (`INTERNET`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`):**  
  Used solely to connect directly to media sources you explicitly choose—including local network **SMB2/SMB3** shares, **DLNA** media servers discovered on your LAN, your self-hosted **Jellyfin** server, direct **Stream URLs**, and websites you navigate to in the built-in **WebView** browser.
- **On-Device Settings & Saved Server Credentials:**  
  Playback preferences (projection, stereo mode, subtitles, language, UI layout), recent URL history, and any optional SMB or Jellyfin server addresses and login credentials you choose to enter are stored **exclusively in private local storage on your device**. These values are transmitted only to the specific local or remote server you connect to—never to the developer.
- **XR, Hand Tracking & Passthrough (`HAND_TRACKING`, `PASSTHROUGH`, `RENDER_MODEL`):**  
  Hand-tracking poses, controller poses, and passthrough video feeds are processed exclusively in real time on-device by Meta Horizon OS / OpenXR for UI interaction and viewing. PW VR Player **never** captures, records, stores, or transmits camera images, passthrough feeds, eye-tracking data, or hand/biometric data.

---

## 3. Third-Party Services & Built-In WebView

When you connect to your own media servers (SMB, DLNA, Jellyfin), open a direct Stream URL, or browse websites using the built-in Android WebView (Meta Quest version), those servers and third-party websites operate independently under their own privacy policies and terms of service. PW VR Player does not intercept or forward your browsing data to the developer.

---

## 4. Data Retention & Deletion

Because PW VR Player stores no user data on external servers, you have complete control over all locally saved settings, history, and saved server credentials on your device. You can delete all stored app data at any time by:

- Clearing the app's storage in **Meta Quest Settings → Storage → PW VR Player → Clear App Data**, or
- Uninstalling **PW VR Player** from your device.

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
