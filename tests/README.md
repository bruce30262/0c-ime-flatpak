# Flatpak 測試

[GitHub Actions](../.github/workflows/flatpak.yml) 使用一般使用者建置。CI 的 Ubuntu 套件只提供建置和測試工具。使用者安裝擴充時需要 Flatpak 版 Fcitx5 及桌面輸入法整合。

## 自動測試

在乾淨的 Linux x86_64 測試帳號中執行。除建置依賴，另需 C++20、GNU ld 或 lld、patch、D-Bus、Xvfb、xauth、GTK 3、Fcitx5 的 GTK 3 輸入模組及可匯入 gi 與 dbus 的 Python。若桌面函式庫安裝在另一套 Python，請設定 GTK_PYTHON。

```bash
export FLATPAK_USER_DIR="$(mktemp -d)"
python3 -B tests/check-build-paths.py --source .
python3 -B tests/test-privacy.py
bash tests/test-config.sh
bash tests/test-menu-launch.sh
./scripts/install-deps.sh
./scripts/build-flatpak.sh
bash tests/test-compat.sh
bash tests/test-bundle.sh
```

- 建置先套用兩份原始補丁，在 SDK 裡以原生模式編譯一次 Fcitx5 外掛。這個外掛只供測試。之後才加入生成的 flatpak-config.h、tray-icons.h 和 ZC_FLATPAK=1，編譯要打包的擴充。原生上游直接套用兩份 patch 即可，無須設定 config.sh。
- 相容性測試使用建置時核對過的上游原始碼，驗證未定義、關閉及啟用 Flatpak 旗標的路徑選擇。模擬沙盒檢查包含錯誤的應用 ID、缺少 runtime 目錄或啟動器、圖示清理。
- 套件測試需要獨立的 FLATPAK_USER_DIR。若能看到已安裝的 ZeroC，會中止以免覆寫。測試結束時卸載測試用擴充。測試使用暫存設定、獨立 D-Bus、Xvfb 和關閉網路的 Flatpak，檢查實際載入的 lib0c.so、中文輸入、退格、選字、取消、混打、右 Shift、英文鍵盤及模型狀態。
- 隱私檢查涵蓋 Git 追蹤檔案、套件內檔案、gzip 內容、常見個人路徑及金鑰格式。未追蹤檔案、舊提交與所有執行期網路行為不在檢查範圍內。

## 更新測試

預設重新安裝同一份 bundle。若已有可信任的舊包，可改用以下命令。測試會要求兩個 commit 不同，先安裝舊包，在暫存目錄寫入自訂輸入習慣和詞彙，再安裝 out/ 中的新包。

```bash
bash tests/test-bundle.sh /path/to/previous.flatpak
```

測試核對設定檔與自訂詞庫的 SHA-256、查詢詞彙、確認更新由套件管理員負責，並檢查內建更新及模型下載指令被拒絕。輸入測試另使用全新暫存設定。跨上游版本時若資料格式有合法變動，請另驗證遷移前後的內容。

## 發佈前還要實測

1. 在實際 X11 和 Wayland 桌面登入，確認候選窗定位、焦點、快捷鍵、狀態列圖示、右鍵設定與詞彙頁。特別檢查 WebKitGTK 是否白屏。
2. 用合成資料確認密碼欄位、隱私輸入、清除學習紀錄及詞庫匯入匯出。同時安裝原生版時，確認不會寫入另一版的資料。
3. 以舊版真實資料格式的測試檔驗證跨版本更新、回復、磁碟不足、更新中斷，以及舊引擎仍運作時的行為。
4. 更換發行版、桌面、顯示驅動或 Fcitx5 父應用後重跑測試。檢查網路行為、相依套件安全更新與對應原始碼後再發佈。
