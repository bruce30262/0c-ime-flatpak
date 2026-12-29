"""Preview a release summary locally or render GitHub Markdown in the build job."""
import argparse
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("tag")
parser.add_argument("--notes", help="new summary to use instead of the default")
parser.add_argument("--repo-url", help="include the installation and source links")
args = parser.parse_args()

match = re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+(?:-[0-9]+)?)-r([1-9][0-9]*)", args.tag)
if not match:
    parser.error("Invalid Flatpak release tag")
version, revision = match.groups()
summary = args.notes
if summary is None:
    # A lightweight tag would return its commit message. Only read the body of
    # our annotated tags, excluding the title and any signature.
    annotation = subprocess.check_output(
        ["git", "tag", "--list", args.tag,
         "--format=%(objecttype)%00%(contents:subject)%00%(contents:body)"],
        encoding="utf-8",
    )
    prefix = "\0".join(("tag", f"0C IME Flatpak {args.tag}", ""))
    if annotation.startswith(prefix):
        summary = annotation.removeprefix(prefix)
    elif revision == "1":
        summary = f"更新至靈犀注音 {version}。"
    else:
        parser.error("Describe the change with --notes when rebuilding.")
summary = "\n".join(line.rstrip() for line in summary.splitlines()).strip()
if not summary or len(summary) > 10000 or "\0" in summary:
    parser.error("Provide a nonempty summary of at most 10000 characters.")

print(summary)
if args.repo_url:
    root = args.repo_url.rstrip("/") + "/blob"
    guide = f"{root}/main/README.md"
    print(f"""
---

[安裝說明]({guide}#下載與安裝) · [更新說明]({guide}#更新)

從 0.9.10 或更早版本升級，請先[遷移舊版]({guide}#舊版遷移)。更新後請重啟 Fcitx5。若桌面不支援重啟，請參閱更新說明。

附件包含對應的原始碼、模型與打包腳本。[來源與授權]({root}/{args.tag}/README.md#來源與授權) · [上游版本](https://github.com/0c-biggo/0c-ime/releases/tag/v{version})""")
