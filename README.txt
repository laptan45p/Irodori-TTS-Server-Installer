# Irodori-TTS-Server-Installer v1.2.1

Windows用の非公式Irodori-TTS-Server簡易インストーラーです。

## v1.2.1: Windows / Python 3.12の導入エラー修正

v5導入時の `Failed to build sentencepiece==0.1.99` を修正しました。
公式v5ソースの古い `<0.2` 制約を、このInstallerのv5環境だけ
`[tool.uv].override-dependencies` で `sentencepiece==0.2.3` に補正します。
0.2.3には [Windows x64 / CPython 3.12用wheel](https://pypi.org/project/sentencepiece/0.2.3/#files) があり、
SentencePieceをソースからビルドしない指定で導入します。v4環境には適用しません。

すでに導入に失敗している場合も、最新ファイルを既存Installerフォルダーへ上書きし、
**`01_Install.bat` を再実行して4または5を選択**してください。
`server-v5`・`tools`・`cache` の削除は不要です。新しい `dependency-fixes.ps1` も必ずコピーします。
補正前の `pyproject.toml` と `uv.lock` は `.before-v1.2.1.bak` として一度だけ保存します。
Pythonのユーザー共通binへの登録を行わず、既存の `python3.12.exe` との競合警告も避けます。

## モデル選択

| 選択 | モデル | Hugging Face ID |
|---|---|---|
| 1（既定） | v4 Large INT8 | `Aratako/Irodori-TTS-v4-Large-Quantized/int8-weight-only` |
| 2 | v4.1-Small オリジナル | `Aratako/Irodori-TTS-v4.1-Small` |
| 3 | v4.1-Small INT8 | `Aratako/Irodori-TTS-v4.1-Small-Quantized/int8-weight-only` |
| 4 | v5-Small オリジナル | `Aratako/Irodori-TTS-v5-Small` |
| 5 | v5-Small INT8 | `Aratako/Irodori-TTS-v5-Small-Quantized/int8-weight-only` |

v4系は `server` / Python 3.10、v5系は `server-v5` / Python 3.12に分けて導入します。
公式のv5推論コードはv4以前のモデルに非対応のため、モデル選択に合わせて実行環境を切り替えます。
初期選択は従来どおり1です。次回からEnterで現在の選択を保持します。

## はじめかた

1. リポジトリをZIPでダウンロードし、すべて展開します。
2. `01_Install.bat` で環境・モデル・接続方法を選びます。
3. `02_Start.bat` でサーバーを起動します。
4. `05_Test_Speech.bat` で音声生成を確認します。

## 導入済み環境の更新・モデル変更

1. サーバーをCtrl+Cで停止します。
2. 最新のファイルを既存Installerフォルダーへ上書きします。`server`・`tools`・`cache` は残します。
3. **v5の初回導入は `01_Install.bat`** を実行し、4または5と実行環境を選びます。専用Python・依存関係を導入します。
4. 導入後は **`06_Select_Model.bat`** で1〜5を選べます。未導入の実行環境を選んだ場合は、設定を変えずに導入手順を案内します。
5. `02_Start.bat` で再起動します。`05_Test_Speech.bat` で音声生成を確認してください。

変更前の `.env` は `server/.env.before-model-日時-ID.bak` に自動バックアップします。
モデル以外の設定と音声ファイルは保持します。古いローカルチェックポイント指定は解除します。
起動時は、この環境の `.env` に保存したモデル指定を使います。
`01_Install.bat` の再実行でもモデルを選べます。既定値は現在のモデルです。
有効なモデルは `active-model.txt` に記録し、起動・診断・HFログイン・音声テストの実行環境を共通に切り替えます。

v5を初めて導入する際、既存v4の接続アドレス・ポート・API認証・APIモデル名・生成待ち時間を引き継ぎます。
v4の `.env` と環境は保持します。v4へ戻す場合は06で1〜3を選んで起動し直してください。
両環境とも既定ポート8088を使うため、切り替え前に起動中サーバーをCtrl+Cで停止してください。

v5の登録音声は `server-v5/voices` に配置します。既存v4のEmbeddingや潜在表現は自動コピーしません。
v5に対応したEmbedding、または話者の参照WAVを用意してください。v4のEmbeddingの互換性は未検証です。
ポートを引き継いだ場合、Companion側のURLを変更する必要はありません。

**Companion側もv5のAPIに対応した版が必要です。** v5では旧 `irodori.caption` を受け付けず、
声の指定は `voice_caption`、話し方は `style_caption` に分かれます。
同梱05の音声テストは、選択した環境に合わせてv4/v5の要求を送り分けます。

詳細は [README.txt](README.txt) を参照してください。

## 検証

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/model-selection.tests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/runtime-profiles.tests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/dependency-fixes.tests.ps1
python -m unittest discover -s tests -p 'test_*.py'
```

5種類の選択、不正入力、設定保存とバックアップ、Python/サーバー切り替え、設定移行、
未導入時の拒否、v4へ戻す操作、v4/v5音声要求の差を確認します。
Windows / CPython 3.12で0.2.3 wheelの導入と、日本語のencode/decodeも実行確認しました。
v5のCUDA依存関係の `uv sync --locked --dry-run` は成功し、lockの変更はSentencePieceのみで、
他のバージョンとGit commitを維持できることを確認しました。
モデルのダウンロードとGPUでの音声生成は未検証です。利用PCで05を実行して確認してください。

## 固定する公式ソース

| 環境 | 公式サーバーcommit | Python |
|---|---|---|
| v4 | `61012c760f22f7b4a6c21c5c5f8f9e148120b6f9` | 3.10 |
| v5 | `a469e35d8c81d5615d6af09d8e5c352f42ea4467` | 3.12 |

v4は公式commitの `uv.lock` をそのまま使います。
v5は公式lockを元に `uv lock --upgrade-package sentencepiece` で補正を反映し、
その後 `uv sync --locked --no-build-package sentencepiece` を実行します。
SentencePiece以外のバージョンと推論コードのGit commitは維持します。
v5のlock内のIrodori-TTSは `2cb61fbec0594815809cb59ed01487b1c7157060` です。
v5本体をv4の環境へ上書きしません。

## 由来

v1.0.1の提供ZIPをベースにモデル選択を追加しています。
元ZIPのSHA-256: `46cd5e0d1d2ca2d937f471e6ccb41a5ce30f81d960974d95aaefadee470c9ce9`

公式サーバー: https://github.com/Aratako/Irodori-TTS-Server


追加の操作案内

03_Diagnose.bat: 選択中の環境を診断します。02を起動した状態で実行してください。
04_HF_Login.bat: Hugging Faceの401/403が出る場合に使用します。
認証情報はcache/huggingfaceへ保存します。導入済みフォルダーは他人へ配布しないでください。

Windows x64、NVIDIA（CUDA 12.8）またはCPUに対応します。CPUは低速です。
専用uv・Portable MinGit・Python・依存関係を自動導入します。NVIDIAドライバーは別途必要です。
モデルは最初の音声生成時に取得します。十分な空き容量とインターネット接続が必要です。
NVIDIAの計算精度はbf16、CPUはfp32です。bf16に非対応のGPUでは.envの精度を見直してください。
GPU/CPUを切り替える際、既存.envのdevice/precision設定も確認してください。

APIモデル名はirodori-ttsです。LAN接続はサーバーPCのIPv4アドレスを使います。
ファイアウォールやルーターの設定は自動変更しません。
生成用ポートの外部公開は行わず、必要なLANから接続してください。

既存設定のバックアップは対応するserverフォルダー内に残ります。
戻す場合はサーバーを停止し、.env.before-model-日時-ID.bakを.envへコピーしてください。
移動すると仮想環境の絶対パスが壊れる場合があるため、別PCでは新規導入してください。
削除する際はサーバーを停止し、必要な.envとvoicesを退避してからInstallerフォルダーを削除します。

このツールは非公式の導入補助です。公式サーバー・モデル・依存ライブラリは各ライセンスに従います。
