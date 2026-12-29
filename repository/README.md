# 維護簽章與 Flatpak 更新來源

本專案以 GitHub Pages 的預設專案網址提供單一 Fcitx5 擴充。發行版的 GitHub Releases 保留歷史套件，Pages 只保留目前的 OSTree 版本。發版時先從暫存的 OSTree 套件庫安裝及測試，簽署通過測試的 commit 和更新索引後，才產生含來源網址及公鑰的 `.flatpak`。

## 首次設定

1. 在 Settings → Pages 選 GitHub Actions。網址採 `https://<owner>.github.io/<repo>/`。若使用自訂網域，發版前要調整 Release workflow 的來源網址，已安裝用戶端會記住最初的網址。
2. 在 Settings → Environments 建立 `flatpak-signing`。選 Selected branches and tags，僅允許 Tag `v*-r*`。在 `github-pages` 也允許此 Tag 規則。保護發版標籤，限制建立、修改與刪除權限。環境規則只限制來源，無法單獨保證 workflow 沒被更改。
3. 將專用主金鑰的 ASCII 公鑰存成 [signing-key.asc](signing-key.asc)。請以獨立可信的管道核對完整指紋。主私鑰和撤銷憑證應保存在離線的加密備份。
4. 僅在 `flatpak-signing` 的 **Environment secrets** 設定以下兩個值。若使用 GitHub CLI，可從檔案讀入，避免將內容留在終端歷史中。

| Secret | 內容 |
|---|---|
| `FLATPAK_GPG_PRIVATE_KEY` | 只含一把簽章子金鑰的 ASCII 私鑰匯出檔，使用 `gpg --armor --export-secret-subkeys '子金鑰完整指紋!'` 匯出 |
| `FLATPAK_GPG_PASSPHRASE` | 子金鑰的單行密碼 |

同時能讀取這兩個值的工作可以代表發行者簽章。建議開啟 Required reviewers，核對標籤指向的 commit、workflow 和簽章腳本再核准。若由同一個人觸發和核准，不要啟用 Prevent self-review。其他分支與 PR 的測試使用臨時金鑰。

## 發行與驗證

上游發布新版時，執行 `./release.sh`，發行說明會自動列出上游版號和連結。已先將版號與雜湊合併到 main、尚未發行時使用 `./release.sh --current`。可在各指令加上 `--dry-run` 預覽。

同一上游版本重打包時，請寫明本次改動，例如 `./release.sh --rebuild --notes "修正系統範圍安裝失敗的問題"`。初稿會留在 Git 標籤註解，僅在建立 Release 時讀取。日後直接在 GitHub 的 Release 頁面編輯，不必重新打包。

- 簽章工作只有讀取權限。它會檢查 Git 提交已在 main 的歷史內，核對 `config.sh`，再用測過的 commit 和 OSTree 物件重建套件庫並檢查完整性。只有匯入步驟取得子金鑰和密碼。
- 清除臨時金鑰圈後，CI 會在隔離環境安裝簽署過的單檔，核對 commit、更新網址、公鑰與簽章。驗證失敗就停止發版。
- 發布工作分別下載簽章成品及建置階段保存的原始碼、模型和發行說明，驗證校驗值，不執行專案腳本。發布成功後才部署 Pages。若只有部署失敗，在該次 Actions 使用 **Re-run failed jobs**，保留原本的 Release 和同一份 Pages 產物。產物保留 7 天，逾期應發行新的打包修訂。請勿移動已發布的標籤。
- 用 `flatpak remote-info zeroc org.fcitx.Fcitx5.Addon.ZeroC` 驗證新版本。若是首次安裝單檔套件，請改用 `flatpak info --show-origin org.fcitx.Fcitx5.Addon.ZeroC` 顯示的來源名稱。核對新舊版本、下載校驗、更新後可輸入，並檢查 `flatpak remotes --show-details` 中該來源沒有 `no-gpg-verify`。
- 用 `gpg --show-keys --with-subkey-fingerprint repository/signing-key.asc` 檢查到期日。目前主金鑰與簽章子金鑰都沒有到期日。發行時會先匯入這份公鑰，因此同一把子金鑰調整效期後，原有的 Secrets 仍可使用。更換子金鑰時，請更新 Secrets，並確認既有用戶端已取得新公鑰。只替換 repo 內的公鑰不會同步更新既有用戶端的信任設定。
- 若懷疑子金鑰外洩，立即停用發布、移除環境 Secrets，使用離線主金鑰撤銷該子金鑰，並另行公告新指紋及安全遷移方式。刪除 Secrets 不能撤回已匯出的私鑰。
