# OffWorkCountdown user guide

[Windows 中文说明](使用说明.md) · [macOS 中文说明](macOS使用说明.md)

## Download and first launch

Open **Releases → Assets**. Windows users can run `OffWorkCountdown.exe` or extract the entire `windows-x64.zip` package. Mac users need `macos-arm64.zip` for Apple M-series chips or `macos-x64.zip` for Intel. “Source code” archives are for developers.

Mac requires macOS 13 or newer. Extract the ZIP, copy `OffWorkCountdown.app` to Applications and open it. Mac builds are not Developer ID signed or Apple notarized; verify the download source and checksums and follow [Apple's security guidance](https://support.apple.com/102445) if macOS blocks opening.

## Windows: set work time and income

1. Open **设置 → 工作与收入**.
2. Enter your start/end times, lunch start, lunch duration, daily pay and working days.
3. Save. Morning and afternoon working durations are calculated automatically.
4. Right-click the tray clock and choose **调整位置** to move the widget.
5. Drag the widget, right-click it for the floating adjustment panel, then click **保存** when finished.

For a 09:00–18:00 schedule with lunch from 12:00 to 13:00, paid working time is eight hours. Income is estimated as daily pay multiplied by completed paid time divided by total paid time. Lunch pauses income growth, while the countdown still targets the final end time. Working days are determined by the shift's start date, including overnight shifts.

The default daily pay is zero: enter your own value to enable a meaningful income estimate. It is a fixed daily-pay estimate, not payroll accounting or currency conversion.

## Windows: choose a layout

Open **设置 → 外观**. The screenshots below are exported by the application's renderer with explicitly supplied documentation values, rather than real personal pay information.

### Compact strip

![Compact strip](screenshots/layout-strip.png)

### Information card

![Information card](screenshots/layout-card.png)

### Analog clock

![Analog clock](screenshots/layout-clock.png)

Digital countdown, analog clock and income can be toggled independently. At least one must remain visible. The analog clock shows the current time; the countdown shows time until the shift ends. The progress indicator uses paid work duration and pauses during lunch.

Under **设置 → 文字**, edit or clear title, labels and the amount prefix. An amount prefix such as a currency symbol changes the displayed text only.

## Windows: move and change opacity

In placement mode, drag the card. Right-click it to open the floating adjustment panel. Drag the panel by its heading or empty area, and use its opacity slider to preview transparency. The panel opens toward the current monitor's usable area near screen edges.

**保存** commits position and opacity. **取消** or Esc restores the previous saved placement. Enter also saves. Closing the panel hides it without saving. Once saved, the widget returns to the desktop layer and mouse input passes through to the desktop.

Use the tray icon to reopen settings or exit. If the icon is hidden, expand the tray overflow area, or run the EXE again to open settings in the existing instance.

## macOS: basic desktop countdown

The Mac edition is a native basic countdown. It supports daily/overnight times, title and progress toggles, placement, opacity and a menu-bar clock. Windows-only income, lunch/workday rules, three layouts and custom labels are not included in the current Mac edition.

![Mac settings](images/macos-settings.png)

1. Set start and end times and click **保存设置**. Defaults are 09:00–18:00.
2. Drag the card to a suitable location. Use the opacity slider if needed.
3. Click **保存并嵌入桌面**. The card moves behind ordinary windows and becomes mouse-transparent.
4. Click the clock icon in the top menu bar for **时间与显示设置**, **调整桌面位置** or **退出**.

![Mac placement view](images/macos-main.png)

The Mac schedule repeats daily, including weekends. It has no persistent Dock icon after launch. Desktop spaces, Stage Manager or wallpaper utilities may affect placement; use the menu-bar position command if necessary. Native builds and logic tests have passed on Apple Silicon and Intel CI; all desktop configurations have not been visually tested.

## Settings, updates and common questions

Windows settings: `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`. Mac settings use standard per-user application preferences. Exit from the tray/menu-bar clock before replacing an executable or app. Keep settings to retain preferences.

Income stays at zero: check daily pay, start time and selected working days. Income pauses during lunch and changes only after enough time has accrued for another cent.

Cannot find the widget: return to the desktop, then use the tray or menu-bar clock to reposition it. Ordinary application windows can cover a desktop widget.

Neither edition replaces the wallpaper image or desktop icons, or enables login autostart automatically.
