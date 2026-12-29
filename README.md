# 靈犀注音 0C for Fcitx5 Flatpak

[靈犀注音 0C](https://github.com/0c-biggo/0c-ime) 的非官方擴充套件，適用於 x86_64 Linux 的 Flatpak 版 Fcitx5（stable）。內含設定程式、字典、神經選字及補標點模型，安裝後可離線使用。

Fcitx5 使用 KDE Runtime，設定程式使用 GNOME Runtime 的 WebKitGTK。安裝或更新時，Flatpak 會嘗試從已設定的來源下載缺少的 Runtime。

## 下載與安裝

**已裝過 0.9.10 或更早的單檔套件？** 請先[遷移舊版](#舊版遷移)，不要直接覆裝。

### 確認安裝範圍

先安裝並設定 [Flatpak 版 Fcitx5](https://flathub.org/apps/org.fcitx.Fcitx5)，再查詢安裝範圍。

```sh
LC_ALL=C flatpak list --columns=application,branch,installation | grep -E '^org\.fcitx\.Fcitx5(\.Addon\.ZeroC)?[[:space:]]'
```

> [!CAUTION]
> **請將 0C 裝在與 Fcitx5 相同的範圍。** 若範圍不一致，執行 `flatpak uninstall --unused` 時，Flatpak 可能會將仍在使用的 0C 當成未使用的套件移除。詳見[安裝範圍不一致或雙重安裝](#安裝範圍不一致或雙重安裝)。

查看 `org.fcitx.Fcitx5` 的 `stable` 那一列。以下以全系統安裝（`system`）為例。若最後一欄是 `user`，請將 `--system` 改為 `--user`。若是自訂安裝名稱，請改用 `--installation=<名稱>`。若有多份，請選桌面正在使用的那一份。

**以下三種方式擇一即可，日後都能用 `flatpak update` 更新。**

### 方式一　一行安裝（推薦）

```sh
flatpak install --system https://bruce30262.github.io/0c-ime-flatpak/zeroc.flatpakref
```

若詢問是否保留 [GitHub Pages 更新來源](https://bruce30262.github.io/0c-ime-flatpak/) `zeroc`，建議選「是」。Flatpak 也可能提示加入 Flathub 以取得 Runtime。

### 方式二　手動加入 GitHub Pages 更新來源

若 `zeroc` 已存在，請先[確認來源網址與公鑰](#舊版遷移)，再單獨執行第二行。

```sh
flatpak remote-add --system zeroc https://bruce30262.github.io/0c-ime-flatpak/zeroc.flatpakrepo &&
flatpak install --system zeroc org.fcitx.Fcitx5.Addon.ZeroC
```

### 方式三　從 GitHub Releases 下載單檔

從[最新 Release](https://github.com/bruce30262/0c-ime-flatpak/releases/latest) 的 **Assets** 下載 `.flatpak`。在下載目錄執行下列指令，將 `<flatpak_file>` 換成完整檔名。

```sh
flatpak install --system "./<flatpak_file>"
```

若一併下載 `SHA256SUMS`，可在安裝前用 `sha256sum -c SHA256SUMS` 核對檔案。從 `0.9.11-r1` 起，正式單檔會自動加入簽章更新來源，CI 測試產物不適用。

### 安裝後

1. 重新啟動 Fcitx5。若桌面不支援重啟，請登出再登入。
2. 開啟 Fcitx5 設定，取消勾選「只顯示目前語言」，搜尋「靈犀」並加入目前的輸入法群組。
3. 切換到靈犀注音。使用標準注音鍵盤時，輸入 `su3cl3` 再按 Enter，應會出現「你好」。

## 設定

切換到靈犀注音後，在 Fcitx5 系統匣圖示上按右鍵，選擇「靈犀注音設定」。

### 匯出我的詞彙

在「我的詞彙」按「匯出」，成功後會顯示完整路徑。可在檔案管理員按 `Ctrl+L`，貼上下列路徑開啟資料夾。

```text
~/.var/app/org.fcitx.Fcitx5/data/zeroc/Downloads/
```

匯出的 `.txt` 只包含自訂詞彙和片語，不含設定或學習紀錄。

## 更新

**目前未上架 Flathub**。關閉設定視窗後，執行 `flatpak update` 即可更新。若只想更新靈犀注音，請執行 `flatpak update org.fcitx.Fcitx5.Addon.ZeroC`。

用 `flatpak info --system org.fcitx.Fcitx5.Addon.ZeroC` 查看套件版本與來源。`-rN` 表示第 N 次打包。從 Pages 安裝通常使用 `zeroc`，單檔安裝通常使用 `zeroc-origin`。

### 舊版遷移

從 0.9.10 或更早的單檔套件升級時，請切換一次更新來源。即使已覆裝新版，也可能沿用舊來源而未驗證簽章。

先備份詞庫、關閉設定視窗並[確認安裝範圍](#確認安裝範圍)。若已有 `zeroc` 來源，請確認網址為 `https://bruce30262.github.io/0c-ime-flatpak/repo/`，且使用[本專案公鑰](repository/signing-key.asc)驗證簽章，再單獨執行第二行。

```sh
flatpak remote-add --system zeroc https://bruce30262.github.io/0c-ime-flatpak/zeroc.flatpakrepo &&
flatpak install --system --reinstall zeroc org.fcitx.Fcitx5.Addon.ZeroC//stable
```

完成後，`flatpak info --system --show-origin org.fcitx.Fcitx5.Addon.ZeroC` 應顯示 `zeroc`。若簽章驗證失敗，請停止更新並回報，勿停用驗證。

### 更新後啟用新版

完成組字後，在 Fcitx5 系統匣圖示上按右鍵，選擇「重新啟動」。可在「靈犀注音設定」→「總覽」查看引擎版本，不含打包尾碼 `-rN`。

若無法重啟（例如 Cinnamon Wayland）或引擎仍是舊版，可依[安裝範圍](#確認安裝範圍)執行下列指令，無須登出。

```sh
flatpak run --system --command=/app/addons/ZeroC/bin/0c-handover org.fcitx.Fcitx5//stable --activate
```

這只會切換背景引擎。新版外掛會在 Fcitx5 下次啟動時載入。

## 移除

先從 Fcitx5 輸入法群組移除「靈犀注音」，再依[安裝範圍](#確認安裝範圍)擇一執行。個人設定和詞庫會保留。

| 安裝範圍 | 移除指令 |
| --- | --- |
| 全系統 | `flatpak uninstall --system org.fcitx.Fcitx5.Addon.ZeroC` |
| 目前使用者 | `flatpak uninstall --user org.fcitx.Fcitx5.Addon.ZeroC` |

## Flatpak 常見問題

### 安裝範圍不一致或雙重安裝

開啟設定或「我的詞彙」時，啟動器會嘗試檢查安裝範圍。若查詢失敗或使用自訂安裝位置，請[手動確認](#確認安裝範圍)。

- **範圍不一致時**，清理未使用的套件可能會移除 0C。請在 Fcitx5 所在的範圍安裝 0C，重啟並確認能輸入後，再移除另一份。
- **雙重安裝時**，選單可能開啟 `user` 的設定程式。若要保留兩份，請展開下方「直接開啟設定」，在 `flatpak info` 和 `flatpak run` 後指定相同的範圍（`--system` 或 `--user`）。

### 找不到 GNOME Runtime

用 `flatpak remotes --system` 確認同一範圍有提供 GNOME Runtime 的來源，再依錯誤提示安裝。若使用其他來源，請將提示中的 `flathub` 換成該來源名稱。

### 可以打字，但無法從選單開啟設定

在桌面終端機執行下列指令開啟設定並查看錯誤。

```sh
flatpak run --command=/app/addons/ZeroC/bin/0c-settings org.fcitx.Fcitx5//stable
```

若錯誤提到 `--host` 或 `org.freedesktop.Flatpak`，可能是 Fcitx5 的工作階段匯流排（Session Bus）權限受限。可用下方指令直接開啟設定，無須放寬權限。

<details>
<summary>直接開啟設定</summary>

先查詢 0C 指定的 GNOME Runtime。

```sh
flatpak info --show-metadata org.fcitx.Fcitx5.Addon.ZeroC//stable | grep '^runtime=org\.gnome\.Platform/'
```

將 `<runtime>` 換成等號右側的完整內容。若沒有輸出，這個方法不適用於已安裝的版本。

```sh
flatpak run --runtime="<runtime>" --command=/app/addons/ZeroC/libexec/0c/settings-launch org.fcitx.Fcitx5//stable
```

</details>

### 「讓 AI 幫你加詞」支援 stdio MCP 嗎？

目前的 Flatpak 套件未包含 `0c-mcp`，因此無法直接使用設定頁中的 stdio MCP 範例。若你的 AI 工具支援 HTTP MCP 或 REST API，請改用其中一種方式。

### GTK 4 的隱私欄位會留下選字紀錄嗎？

有可能。一般文字欄位的私密標記（`PRIVATE`）可能未傳到輸入法。在 Linux Mint 27 Cinnamon X11（GTK 4.22.4、`fcitx5-frontend-gtk4` 5.1.6-1）的測試中，原生版與 Flatpak 版都記住了這類欄位中的選字，受測的密碼欄位則沒有留下學習紀錄。

若要停止學習，請在輸入前到「靈犀注音設定」→「選字」關閉「記住我選的字詞」。這會影響所有應用程式，已學過的詞彙仍會保留。

## 來源與授權

原始碼、字典和模型來自 [0C 上游 Releases](https://github.com/0c-biggo/0c-ime/releases)。0C 自有程式和本專案的打包腳本採 AGPL-3.0-only，自有圖示採 CC BY-SA 4.0，選字及補標點模型採 MIT，其他元件依各自授權。套件內的 `share/licenses/0c-ime/` 包含授權條款、來源清單與打包說明。自 0.9.11 起，套件直接使用[上游內建的 Flatpak 支援](https://github.com/0c-biggo/0c-ime/pull/166)，無須修改上游原始碼。

同一版 [Release](https://github.com/bruce30262/0c-ime-flatpak/releases) 的 **Assets** 提供上游原始碼（`0c-ime-<上游版本>.tar.xz`）、模型（`0c-ime-models-<上游版本>.tar.xz`）及打包原始碼（`0c-ime-flatpak-<套件版本>.tar.gz`）。下載這三個檔案與 `SOURCES.sha256` 後，執行 `sha256sum -c SOURCES.sha256` 驗證。建置步驟見[測試說明](tests/README.md)。

在上游原始碼目錄執行 `go mod vendor` 可取得 Go 相依套件的原始碼。在 `platforms/settings/` 執行 `cargo vendor --locked` 可取得 Rust 相依套件的原始碼。套件內的 `share/licenses/0c-settings/NOTICES.txt` 也列出各 Rust 套件的原始碼下載網址。
