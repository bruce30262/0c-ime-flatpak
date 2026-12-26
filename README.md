# 靈犀注音 0C for Fcitx5 Flatpak

這是 [0c-biggo/0c-ime](https://github.com/0c-biggo/0c-ime) 的非官方 Flatpak 擴充，目標為 x86_64、Flatpak Fcitx5 stable 與 KDE 6.11。擴充套件 ID 為 `org.fcitx.Fcitx5.Addon.ZeroC`，輸入法 ID 沿用上游的 `zuin`。套件包含字典、神經選字及補標點模型，第一次打字不必下載資料。

## 下載與安裝

目前未上架 Flathub。請登入 GitHub，在本專案的 **Actions → 0C Flatpak** 選擇 main 分支上成功的建置，從 **Artifacts** 下載 `fcitx5-0c-ime-x86_64` 並解壓縮。套件需手動下載及更新，`flatpak update` 不會追蹤 GitHub 上的新版本。

先確認使用 Flatpak 版 Fcitx5，且桌面已配置好 Fcitx5 輸入。若曾手動安裝 0C，請先備份詞庫，檢查有沒有使用者目錄中的 `addon/0c.conf` 和 `inputmethod/zuin.conf` 蓋過擴充套件。

只需安裝一個 `.flatpak`。在檔案管理員開啟套件，或在下載目錄執行

```sh
sha256sum -c SHA256SUMS
flatpak install --user ./fcitx5-0c-ime_0.9.8-1_x86_64.flatpak
```

登出再登入，或在 X11 執行 `flatpak run org.fcitx.Fcitx5 -r` 重啟。開啟 Fcitx5 設定，取消「只顯示目前語言」，搜尋「靈犀」並加入目前群組。切換到靈犀後，打 `su3cl3` 按 Enter 應送出「你好」。

## 設定

切換到靈犀，右鍵點擊 Fcitx5 系統匣圖示，選「靈犀注音設定」即可直接開啟官方設定程式。選「我的詞彙」可直接進入詞彙頁。兩個入口都不會建立開始選單捷徑或要求額外確認。

也可以在終端機執行

```sh
flatpak run --command=/app/addons/ZeroC/bin/0c-settings org.fcitx.Fcitx5
```

套件使用上游 0.9.8 官方 Linux 發行檔中的 Tauri 設定程式，附帶 WebKitGTK 4.1、JavaScriptCore、輔助程序和所需的額外函式庫。使用者不需要另裝 GNOME Platform。X11 啟動設定視窗時預設停用 WebKit DMA-BUF 渲染，以避開虛擬機白畫面。這個環境變數只套用在設定程式及其子行程。未提供 IBus 或 MCP。

上游預設啟用神經選字、關閉中英混打。要調整鎖定的項目，先到「輸入習慣」複製一份。以下命令示範首次啟用混打與統計選字。

```sh
zeroc() { flatpak run --command=/app/addons/ZeroC/bin/0c-update org.fcitx.Fcitx5 "$@"; }
zeroc status
zeroc profile copy 0c --name 我的注音
zeroc set mixed-input on selection statistical -apply
```

切換回神經選字可用 `zeroc set selection neural -apply`。若顯示找不到 systemd-run，工具會改為直接啟動引擎，可用 `zeroc status` 確認。只有 Flatpak 更新可替換已安裝的程式與模型，單檔安裝須手動安裝新版。

設定與個人詞庫在 `~/.var/app/org.fcitx.Fcitx5/data/zeroc/.local/share/` 的 `0c/settings.json` 與 `zuin/user.json`。先停止輸入法再備份。移除時先從群組移除「靈犀」，執行 `flatpak uninstall --user org.fcitx.Fcitx5.Addon.ZeroC` 並重新登入。此操作會保留個人資料。

## 更新

從 GitHub 下載的單檔不會自動追蹤 GitHub Releases。下載新版安裝檔及配套的 SHA256SUMS，先確認來源，再核對檔案。以下命令使用目前版本的檔名，升級時請替換成新版。關閉設定視窗並完成組字後執行。

```sh
sha256sum -c SHA256SUMS
flatpak install --user --reinstall --bundle ./fcitx5-0c-ime_0.9.8-1_x86_64.flatpak
```

重新登入桌面，確認 Fcitx5 已使用新版。套件採上游的套件管理模式，0C 不會自行下載、替換或排程更新。更新前請先備份個人資料，尤其是跨版本更新。相同下載來源提供的雜湊只能協助核對檔案，不能取代發行者簽章。

## GitHub Actions

[工作流程](.github/workflows/flatpak.yml) 在分支推送、Pull Request 和手動觸發時執行。成功後可在該次執行的 Artifacts 下載 `fcitx5-0c-ime-x86_64`，內含單一擴充套件與 SHA256SUMS，保留 7 天。工作流程僅要求讀取儲存庫內容，不建立 Release。請只安裝可信任提交的成品。

## 本機建置

在支援 Flatpak 的 x86_64 Linux 上使用一般使用者帳號，準備 Bash、Git、curl、Python 3.9 以上、GNU coreutils、tar、gzip、xz 和 Flatpak。建置需可連線至 Flathub、GitHub、上游下載站及 Go 模組服務。在專案根目錄執行

```sh
./scripts/build-cached.sh
```

腳本會使用已安裝的依賴，缺少的 Fcitx5、SDK 和 GNOME Platform 會裝到專案的 `.cache/flatpak`。若要直接使用既有的 Flatpak 安裝環境，可自行執行 `./scripts/install-deps.sh` 及 `./scripts/build-flatpak.sh`。成品輸出至 `out/`。

[config.sh](config.sh) 集中定義打包版本、架構和路徑。建置前會核對父應用的 runtime、SDK、分支與擴充掛載點。[來源準備腳本](scripts/prepare-source.sh) 依 SHA-256 核對原始碼、模型、官方設定程式與 Go 工具鏈，核對 go.sum 後在停用網路的建置沙盒中編譯。SDK 和 GNOME Platform 依分支更新，需定期重建以納入 WebKitGTK 修補。套件沿用父應用的沙盒權限，日常執行時不保證全程離線。

支援範圍取決於 Flatpak、父應用與桌面輸入法整合。更換發行版、桌面環境或 Fcitx5 runtime 後，請依[測試說明](tests/README.md)驗證。尚未支援 ARM64。

## 來源與授權

[上游 Release](https://github.com/0c-biggo/0c-ime/releases/tag/v0.9.8-1) 提供原始碼、字典和模型。0C 程式採 AGPL-3.0-only。上游圖示採 CC BY-SA 4.0，模型採 MIT，其他元件依各自授權。套件內的 `share/licenses/0c-ime/` 包含條款、來源清單與修改補丁。打包腳本採 AGPL-3.0-only。此階段僅供本機測試，對外發布前還需準備對應原始碼及完整授權資料。
