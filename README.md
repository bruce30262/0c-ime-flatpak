# 靈犀注音 0C for Fcitx5 Flatpak

這是 [靈犀注音 0C](https://github.com/0c-biggo/0c-ime) 的非官方 Flatpak 擴充套件，適用於 x86_64 Linux 上的 Flatpak 版 Fcitx5（stable）。套件已包含設定程式、字典、神經選字和補標點模型，第一次打字即可離線使用。

## 下載與安裝

1. 確認桌面已使用 Flatpak 版 Fcitx5。若尚未安裝，請先依 [Flathub 的 Fcitx5 頁面](https://flathub.org/apps/org.fcitx.Fcitx5) 安裝並設定桌面輸入法。
2. 前往 [GitHub Releases](https://github.com/bruce30262/0c-ime-flatpak/releases)，從最新版的 **Assets** 下載 `.flatpak` 檔案。
3. 若一併下載了同一版本的 `SHA256SUMS`，可先在下載目錄執行 `sha256sum -c SHA256SUMS` 核對檔案。
4. 在下載目錄開啟終端機，將下方的 `<flatpak_file>`（含尖括號）換成下載的完整檔名，再執行安裝。

   ```sh
   flatpak install --user "./<flatpak_file>"
   ```

5. 登出再登入桌面。開啟 Fcitx5 設定，取消勾選「只顯示目前語言」，搜尋「靈犀」並加入目前的輸入法群組。
6. 切換到靈犀注音，輸入 `su3cl3` 再按 Enter，應該會出現「你好」。

## 設定

切換到靈犀注音後，在 Fcitx5 系統匣圖示上按右鍵，選擇「靈犀注音設定」。若要啟用中英混打或更改選字模式，請先在「輸入習慣」複製一份預設設定，再編輯副本。

### 匯出我的詞彙

在「我的詞彙」按「匯出」後，畫面會顯示完整檔名。要找到匯出的文字檔，請在檔案管理員按 `Ctrl+L`，貼上下列路徑並按 Enter。

```text
~/.var/app/org.fcitx.Fcitx5/data/zeroc/Downloads/
```

這是 Flatpak 版的專用資料夾。若要備份，請將匯出的 `.txt` 檔複製到其他位置。

## 更新

目前未上架 Flathub，`flatpak update` 不會自動取得 GitHub 上的新版。請先備份個人資料、關閉設定視窗，再從 [GitHub Releases](https://github.com/bruce30262/0c-ime-flatpak/releases) 下載新版，使用上方的安裝指令直接更新。完成後登出再登入桌面。

## 移除

先在 Fcitx5 設定中從輸入法群組移除「靈犀注音」，再執行以下指令並重新登入桌面。個人設定和詞庫會保留。

```sh
flatpak uninstall --user org.fcitx.Fcitx5.Addon.ZeroC
```

## 來源與授權

原始碼、字典和模型來自 [0C 上游 Releases](https://github.com/0c-biggo/0c-ime/releases)。0C 程式和本專案的打包腳本採 AGPL-3.0-only，圖示採 CC BY-SA 4.0，模型採 MIT，其他元件依各自授權。套件內的 `share/licenses/0c-ime/` 包含授權條款、來源清單與修改補丁。
