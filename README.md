# 靈犀注音 0C for Fcitx5 Flatpak

這是 [靈犀注音 0C](https://github.com/0c-biggo/0c-ime) 的非官方 Flatpak 擴充套件，適用於 x86_64 Linux 上的 Flatpak 版 Fcitx5（stable）。套件已包含設定程式、字典、神經選字和補標點模型，安裝後即可離線使用。

Fcitx5 使用 KDE Runtime，設定視窗使用 GNOME Runtime 提供的 WebKitGTK。若缺少指定版本，首次安裝或更新時 Flatpak 會嘗試從已設定的來源下載，請保持網路連線。

## 下載與安裝

1. 確認桌面已使用 Flatpak 版 Fcitx5。若尚未安裝，請先依 [Flathub 的 Fcitx5 頁面](https://flathub.org/apps/org.fcitx.Fcitx5) 安裝並設定桌面輸入法。
2. 前往 [GitHub Releases](https://github.com/bruce30262/0c-ime-flatpak/releases)，從最新版的 **Assets** 下載 `.flatpak` 檔案。
3. 若一併下載了同一版本的 `SHA256SUMS`，可先在下載目錄執行 `sha256sum -c SHA256SUMS` 核對檔案。
4. 在下載目錄開啟終端機，查詢 Fcitx5 的安裝範圍。最後一欄的 `user` 代表目前使用者，`system` 代表全系統。

   ```sh
   LC_ALL=C flatpak list --columns=application,branch,installation | grep -E '^org\.fcitx\.Fcitx5(\.Addon\.ZeroC)?[[:space:]]'
   ```

5. **將 0C 裝在與 Fcitx5 相同的範圍。** 找到 `org.fcitx.Fcitx5` 的 `stable` 那一列，只執行對應的一條指令。將 `<flatpak_file>`（含尖括號）換成下載的完整檔名。

   | 安裝範圍 | 安裝或更新指令 |
   | --- | --- |
   | `user` | `flatpak install --user "./<flatpak_file>"` |
   | `system` | `flatpak install --system "./<flatpak_file>"` |

   系統安裝可能需要管理員授權。若兩種範圍都有 Fcitx5，請選桌面實際啟動的那一份，並參考下方的雙重安裝說明。

6. 登出再登入桌面。開啟 Fcitx5 設定，取消勾選「只顯示目前語言」，搜尋「靈犀」並加入目前的輸入法群組。
7. 切換到靈犀注音，輸入 `su3cl3` 再按 Enter，應該會出現「你好」。

## 設定

切換到靈犀注音後，在 Fcitx5 系統匣圖示上按右鍵，選擇「靈犀注音設定」。若要啟用中英混打或更改選字模式，請先在「輸入習慣」複製一份預設設定，再編輯副本。

### 匯出我的詞彙

在「我的詞彙」按「匯出」後，畫面會顯示完整檔名。要找到匯出的文字檔，請在檔案管理員按 `Ctrl+L`，貼上下列路徑並按 Enter。

```text
~/.var/app/org.fcitx.Fcitx5/data/zeroc/Downloads/
```

這是 Flatpak 版的專用資料夾。若要備份，請將匯出的 `.txt` 檔複製到其他位置。

## 更新

自 `v0.9.10` 之後，Flatpak 版本在完整的上游版本後加上 `-rN`，表示第 N 次打包。例如 `0.9.11-r2` 是上游 `0.9.11` 的第 2 次打包，`0.9.11-1-r1` 則是上游 `0.9.11-1` 的首次打包。舊版保留原名。

目前未上架 Flathub，`flatpak update` 不會自動取得 GitHub 上的新版。請先備份個人資料、關閉設定視窗，再從 [GitHub Releases](https://github.com/bruce30262/0c-ime-flatpak/releases) 下載新版。依照[下載與安裝](#下載與安裝)第 4 步確認 `org.fcitx.Fcitx5.Addon.ZeroC` 和 Fcitx5 的範圍一致，再用第 5 步的對應指令更新。

**安裝完成後，請先完成組字，再從 Fcitx5 右鍵選單選「重啟」。** 重新啟動時，0C 會檢查背景引擎，必要時切換到新版。可在「靈犀注音設定」的「總覽」確認「目前執行的輸入引擎」版本。

若桌面不提供「重啟」（例如 Cinnamon Wayland），或引擎版本仍未更新，可以執行以下指令，無須登出。此指令適用於包含 `0c-handover` 的新版套件。

```sh
flatpak run --command=/app/addons/ZeroC/bin/0c-handover org.fcitx.Fcitx5//stable --activate
```

這條指令只切換背景引擎。新版設定可立即開啟，Fcitx5 載入的插件則在桌面下次啟動 Fcitx5 時才會換新。從不含 `0c-handover` 的舊套件（包括最初發布的 v0.9.9）升級後，若舊選單無法開啟設定，請參考[常見問題](#flatpak-常見問題)中的啟動指令。

## 移除

先在 Fcitx5 設定中從輸入法群組移除「靈犀注音」。依照 `org.fcitx.Fcitx5.Addon.ZeroC` 所在的範圍選擇一條指令，完成後重新登入桌面。個人設定和詞庫會保留。

| 安裝範圍 | 移除指令 |
| --- | --- |
| `user` | `flatpak uninstall --user org.fcitx.Fcitx5.Addon.ZeroC` |
| `system` | `flatpak uninstall --system org.fcitx.Fcitx5.Addon.ZeroC` |

## Flatpak 常見問題

* **GTK 4 的隱私欄位會留下選字紀錄嗎？**

有可能。部分 GTK 4 應用程式會將一般文字欄位標記為私密（`PRIVATE`），但這個標記可能沒有傳到輸入法。在 Linux Mint 27 Cinnamon X11（GTK 4.22.4、`fcitx5-frontend-gtk4` 5.1.6-1）的測試中，原生版和 Flatpak 版的 0C 都記住了這類欄位中的選字。受測的密碼欄位則沒有留下學習紀錄。

若不希望 0C 記住新的選字，請在輸入前開啟「靈犀注音設定」→「選字」，關閉「記住我選的字詞」。這項設定會影響所有應用程式，已學過的詞彙仍會保留。

* **開啟設定時出現安裝範圍提醒**

開啟「靈犀注音設定」或「我的詞彙」時，啟動器會檢查 `user` 和 `system` 的安裝情況。若 Fcitx5 和 0C 分屬不同範圍，請依提示在 Fcitx5 所在的範圍安裝 0C，重新登入並確認能輸入，再移除舊範圍的 0C。按「繼續開啟設定」不會改動已安裝的套件。

若同時缺少 GNOME Runtime，請先統一 0C 和 Fcitx5 的安裝範圍。安裝 0C 時 Flatpak 會嘗試取得 Runtime，重新登入後仍有提示再手動安裝。

這項檢查需要 0C 已經載入。若選單沒有出現，或使用自訂安裝位置，請先依安裝步驟 4 手動核對。

* **雙重安裝，設定視窗開到另一份**

建議讓 Fcitx5 和 0C 只在同一個範圍各安裝一份。若兩個範圍都有 Fcitx5，選單啟動設定時會優先使用 `user` 的版本，可能和桌面正在使用的版本不同。需要保留兩份時，請使用下方「直接開啟設定」的方式，在查詢和啟動指令中分別使用 `flatpak info --system` 和 `flatpak run --system` 指定系統版本，或改用 `--user` 指定使用者版本。

* **清理未使用的套件後，靈犀注音消失了**

若 Fcitx5 裝在 `system`、0C 裝在 `user`，執行 `flatpak uninstall --user --unused` 時，Flatpak 可能會將 0C 列為未使用。請先檢查清理清單。若已移除，請依照上方步驟在 Fcitx5 所在的範圍重新安裝。若兩處都有 0C，確認新安裝正常後，再移除多餘的那份擴充套件。

* **安裝時找不到所需的 Runtime**

0C 套件從 GitHub Releases 下載，GNOME Runtime 則由 Flatpak 來源提供。執行 `flatpak remotes --user` 或 `flatpak remotes --system`，確認安裝範圍內有提供該版本的來源。只在另一個範圍設定來源時，自動下載可能失敗。若設定視窗提示缺少 GNOME Runtime，請先確認安裝範圍。提示中的 `flathub` 是來源名稱，使用其他來源時，請換成提供指定版本的來源名稱。

* **可以打字，但無法從選單開啟「靈犀注音設定」**

請在桌面終端機執行下列指令查看啟動錯誤。若系統匣沒有右鍵選單，也可以用這條指令開啟設定。

```sh
flatpak run --command=/app/addons/ZeroC/bin/0c-settings org.fcitx.Fcitx5//stable
```

若訊息提到 `--host` 或 `org.freedesktop.Flatpak`，請檢查是否曾用 Flatseal 或 `flatpak override` 限制 Fcitx5 的工作階段匯流排（Session Bus）。選單透過 `flatpak-spawn --host` 請主機執行 `flatpak run`，設定程式仍在 Fcitx5 的沙盒內執行。使用 Flathub 版 Fcitx5 的預設權限即可，請勿為此開放整條匯流排。

<details>
<summary>如何在不變更權限的情況下直接開啟設定？</summary>

在桌面終端機查詢 0C 指定的 GNOME Runtime。

```sh
flatpak info --show-metadata org.fcitx.Fcitx5.Addon.ZeroC//stable | grep '^runtime=org\.gnome\.Platform/'
```

若有輸出，將下方的 `<runtime>` 換成等號右側的完整內容，再執行指令。若沒有輸出，這個方法不適用於已安裝的版本。

```sh
flatpak run --runtime="<runtime>" --command=/app/addons/ZeroC/libexec/0c/settings-launch org.fcitx.Fcitx5//stable
```

</details>

## 來源與授權

原始碼、字典和模型來自 [0C 上游 Releases](https://github.com/0c-biggo/0c-ime/releases)。0C 程式和本專案的打包腳本採 AGPL-3.0-only，圖示採 CC BY-SA 4.0，模型採 MIT，其他元件依各自授權。套件內的 `share/licenses/0c-ime/` 包含授權條款、來源清單與打包說明。自 0.9.11 起，套件直接使用[上游內建的 Flatpak 支援](https://github.com/0c-biggo/0c-ime/pull/166)，無須修改上游原始碼。

同一版 [Release](https://github.com/bruce30262/0c-ime-flatpak/releases) 的 **Assets** 提供對應的上游原始碼（`0c-ime-<上游版本>.tar.xz`）、模型（`0c-ime-models-<上游版本>.tar.xz`）及打包原始碼（`0c-ime-flatpak-<套件版本>.tar.gz`）。下載這三個檔案與 `SOURCES.sha256` 後，可在下載目錄執行 `sha256sum -c SOURCES.sha256` 驗證。建置步驟見[測試說明](tests/README.md)。

在上游原始碼目錄執行 `go mod vendor` 可依 `go.mod` 和 `go.sum` 取得 Go 相依套件的原始碼。在 `platforms/settings/` 執行 `cargo vendor --locked` 可依 `Cargo.lock` 取得 Rust 相依套件的原始碼。套件內的 `share/licenses/0c-settings/NOTICES.txt` 也列出各 Rust 套件的原始碼下載網址。
