# Flatpak 測試

[GitHub Actions](../.github/workflows/flatpak.yml) 使用一般使用者建置。CI 的 Ubuntu 套件只提供建置和測試工具。使用者安裝擴充時需要 Flatpak 版 Fcitx5 及桌面輸入法整合。

## 自動測試

在乾淨的 Linux x86_64 測試帳號中執行。除建置依賴，另需 GnuPG、OSTree、GNU Make、C++20、GNU ld 或 lld、D-Bus、gdbus（Ubuntu 的 libglib2.0-bin）、Xvfb、xauth、xwininfo（Ubuntu 的 x11-utils）、GTK 3、Fcitx5 的 GTK 3 輸入模組及可匯入 gi 與 dbus 的 Python。若桌面函式庫安裝在另一套 Python，請設定 GTK_PYTHON。

```bash
export FLATPAK_USER_DIR="$(mktemp -d)"
python3 -B tests/check-build-paths.py --source .
python3 -B tests/test-privacy.py
python3 -B tests/test-handover.py
python3 -B tests/test-release.py
bash tests/test-config.sh
bash tests/test-menu-launch.sh
bash tests/test-import-signing-key.sh
bash tests/test-repo-update.sh
./scripts/install-deps.sh
./scripts/build-flatpak.sh
bash tests/test-compat.sh
bash tests/test-bundle.sh
```

若要測試發版用的 OSTree 流程，在上面的 `build-flatpak.sh` 和 `test-bundle.sh` 都加上 `--repo-only`。建置會保留 `out/unsigned/`，若已有同名目錄會停止。測試會從暫存副本安裝基準版，再用 `flatpak update` 更新到待簽署的 commit，同樣驗證詞庫、設定與輸入。一般手動建置和 PR 仍測試單檔。

- 建置時先在 SDK 以原生模式編譯 Fcitx5 外掛供測試，再以 `-DZC_FLATPAK=1` 和生成的 `flatpak-config.h` 編譯擴充套件。兩者均直接使用上游 0.9.11 起提供的原始碼。
- `test-config.sh` 和 `check-package.py` 核對 MetaInfo 的 UTC 日期與 AppStream 目錄的 Unix 時間戳，讓 Mint 更新管理員能讀取版本。
- 相容性測試使用建置時核對過的上游原始碼，驗證未定義、關閉及啟用 Flatpak 旗標的路徑選擇。模擬沙盒檢查包含錯誤的應用 ID、缺少 runtime 目錄或啟動器、圖示清理。
- 套件測試需要獨立的 FLATPAK_USER_DIR。若能看到已安裝的 ZeroC，會中止以免覆寫。測試結束時卸載測試用擴充。測試使用暫存設定、獨立 D-Bus、Xvfb 和關閉網路的 Flatpak，檢查實際載入的 lib0c.so、中文輸入、退格、選字、取消、混打、右 Shift、英文鍵盤及模型狀態。
- `test-repo-update.sh` 測試簽章來源的安裝、遷移、更新與拒絕不受信任的更新。另以一般使用者在獨立的 D-Bus 工作階段執行 `flatpak-system-helper --session`，驗證 `--system` 安裝和更新，避免漏掉只有系統安裝服務才會遇到的錯誤。
- `test-signed-bundle.sh` 在獨立安裝範圍離線安裝單檔，檢查校驗值、commit、更新網址和公鑰，再用指定公鑰驗簽。一般測試使用臨時金鑰和小型套件，發版時另驗證實際成品。
- `test-runtime.sh` 讀取已安裝的 metadata，以臨時 Flatpak 來源、小型套件和隔離的 user 安裝驗證 GNOME Runtime 自動安裝、清理後保留，以及移除 0C 後的清理行為。若還有程式使用同一個 Runtime，測試會確認它保留到最後一個程式移除。此測試不會清理桌面使用者的套件。
- `test-settings.py` 在 Xvfb 和無 Session Bus 的沙盒中直接開啟 GNOME 設定視窗，檢查主內容區有顯示，再經 KDE 入口確認 Zenity 權限提示可見。主內容區的像素對比只用來檢出空白視窗。正常選單路徑、文字內容和 Wayland 仍需桌面驗證。
- `test-menu-launch.sh` 用模擬指令檢查 X11 與 Wayland 環境、設定頁參數、檔案缺失、user 和 system 安裝提示、主機通訊失敗以及其他啟動錯誤。範圍測試涵蓋兩種混裝方向、雙重安裝、查詢失敗和避免重複提醒，並確認提醒後仍會開啟原本指定的頁面。
- 隱私檢查涵蓋 Git 追蹤檔案、發版用的打包原始碼封存檔、套件內檔案、gzip 內容、常見個人路徑及金鑰格式。套件測試也會確認新建詞庫的 AI 加詞 API 預設關閉。未追蹤檔案、舊提交與實際網路流量不在檢查範圍內。

## 更新測試

標籤格式為 `v<上游版本>-r<打包修訂號>`。例如上游 `0.9.11-1` 首次打包為 `v0.9.11-1-r1`，再次打包為 `v0.9.11-1-r2`。舊版保留原標籤，視為首次打包。

- `./release.sh` 偵測上游新版，更新雜湊並將 `pkgrel` 重設為 1。發行說明預設寫「更新至靈犀注音 X.Y.Z」，並附上游連結。
- `./release.sh --rebuild --notes "修正系統範圍安裝失敗的問題"` 將 `pkgrel` 加 1，保留上游版本與雜湊。
- `./release.sh --current` 僅用於發佈已手動備妥且尚未發佈的版本。

重打包（`-r2` 起）須用 `--notes` 說明改動。測試會確認 CI 能從標籤讀出摘要，且版本提交只修改 `config.sh`。

以上指令會推送至 GitHub，發布成功後一律設為 Latest。加上 `--dry-run` 會檢查工作目錄、遠端分支與標籤並預覽版號，不修改檔案或推送。`python3 tests/test-release.py` 以暫存 Git 倉庫離線驗證發版流程。若只想測試建置，可手動執行 0C Flatpak workflow 並下載產物。

預設用相同內容建立另一個 commit，從暫存的 OSTree 套件庫安裝基準版。測試會寫入自訂輸入習慣和詞彙，升級後再核對 commit 和資料。也可以用以下命令測試兩個可信任的單檔套件。若舊包來自已簽章的正式 Release，新包也必須通過該來源的簽章驗證，不能直接換成本機未簽章的建置。

```bash
bash tests/test-bundle.sh /path/to/previous.flatpak
```

測試核對設定檔與自訂詞庫的 SHA-256、查詢詞彙、確認更新由套件管理員負責，並檢查內建更新及模型下載指令被拒絕。輸入測試另使用全新暫存設定。跨上游版本時若資料格式有合法變動，請另驗證遷移前後的內容。

自動測試不會重啟桌面的 Fcitx5。請在測試帳號中從舊版升級，並分別檢查 Fcitx5 插件與 0C 引擎。在各程序的 `/proc/<PID>/root` 下讀取 `.flatpak-info` 的 `app-extensions`，確認載入的套件 commit。

1. 先輸入「你好」，確定舊引擎正在執行。安裝新包後，若 Fcitx5 提供「重啟」，手動重啟並確認插件和引擎都換新。若引擎尚未啟動，確認初次輸入仍可啟動。
2. 桌面不允許重啟時，保留原 Fcitx5。組字期間執行 README 的 `--activate`，確認拒絕切換且仍可完成「你好」。完成組字後再次執行，確認只有引擎換新，重複執行不重啟引擎。
3. 再次輸入「你好」，開啟新版設定，確認沒有常駐的交接程序。另測上游版號相同但打包 commit 不同的更新，以及舊版選單已失效時的設定啟動指令。

## 發佈前還要實測

1. 在實際 X11 和 Wayland 桌面登入，確認候選窗定位、焦點、快捷鍵、狀態列圖示、右鍵設定與詞彙頁。特別檢查 WebKitGTK 是否白屏。
2. 用合成資料確認密碼欄位、隱私輸入、清除學習紀錄及詞庫匯入匯出。同時安裝原生版時，確認不會寫入另一版的資料。
3. 以舊版真實資料格式的測試檔驗證跨版本更新、回復、磁碟不足、更新中斷，以及舊引擎仍運作時的行為。
4. 更換發行版、桌面、顯示驅動或 Fcitx5 父應用後重跑測試。檢查網路行為、相依套件安全更新與對應原始碼後再發佈。
5. 在測試帳號中分別測試同為 system、同為 user 的安裝和升級。查驗 `flatpak list --columns=application,branch,installation`，確認清理不會移除仍被其他程式使用的 Runtime。請勿在平常使用的安裝範圍執行自動清理測試。
6. 連續切換桌面而不重開機，確認 KDE 側的 Fcitx5 與 GNOME 側的設定視窗載入同一個 0C commit。X11 的設定視窗應停用 DMA-BUF，Wayland 應使用目前登入階段的顯示環境。測試限制權限時只覆寫單次啟動參數，另驗證畫面提供的直接啟動指令。
