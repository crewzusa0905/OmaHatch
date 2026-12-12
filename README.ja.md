<p align="center">
  <a href="README.md">English</a> | <strong>日本語</strong>
</p>

<p align="center">
  <img src="docs/media/icon.png" width="128" alt="">
</p>

<h1 align="center">OmaHatch — Omarchy, on your Mac.</h1>

<p align="center">
  Mac で Omarchy を動かす、Underlay ベースの非公式 macOS アプリ<br><br>
  <a href="https://crewzusa0905.github.io/OmaHatch/?lang=ja">Web サイト</a> ·
  <a href="https://github.com/crewzusa0905/OmaHatch/releases">Releases</a> ·
  <a href="docs/building.md">ビルド手順</a>
</p>

OmaHatch 0.1.0 は Underlay 0.1.4（上流コミット `fd8d84d`）をベースにしています。

![macOS 上の OmaHatch ウィンドウ内で動作する Omarchy（btop と fastfetch を起動中）](docs/media/omahatch-desktop.png)

## なぜ OmaHatch を作ったのか

Omarchy は大好きで全てのマシンで使いたいのですが、iOS 開発ではどうしても macOS が必要になるシーンがあり、完全に macOS を手放すことができません。だからこそ Mac の上でも少しでも快適に Omarchy を使いたいと思い、パフォーマンスに優れた [Underlay](https://github.com/seg6/underlay) をフォークして Omarchy を動かせるようにしました。

## 仕組み

OmaHatch は、Apple Silicon Mac 上の Linux 仮想マシンで Omarchy デスクトップを動かします。macOS はそのまま動き続け、Linux デスクトップをウィンドウまたはフルスクリーンで表示できます。

```text
macOS アプリ (OmaHatch)  ↔  Underlay 仮想マシン  ↔  Arch Linux ARM 上の Omarchy
```

- **OmaHatch**: 普段起動する macOS アプリです。仮想マシンの管理、画面表示、キーボード・トラックパッド入力の引き渡しを担います。
- **Underlay**: 仮想化エンジンです。ゲスト Linux と Mac の GPU・音声・ネットワークを高速につなぎます。
- **Omarchy**: VM 内の Arch Linux ARM 上で動作します。Hyprland やデスクトップ設定、日常的に使う Linux アプリ一式を提供します。

初回起動時に Linux アカウントと共有フォルダを設定すると、同梱のビルダーが公式リポジトリからまっさらな Omarchy ディスクを自動構築します。2 回目以降は同じディスクを再利用するため、アプリ・設定・ファイルはそのまま維持されます。**Control–Option–Command–H**（`⌃⌥⌘H`）でいつでも macOS へ戻れます。

Linux 側のデスクトップやパッケージは VM 内で `omarchy update` を実行して更新できます。OmaHatch 本体や Underlay エンジンの更新は新しい macOS アプリビルドとして提供されます。各コンポーネントの詳細は [Architecture](docs/architecture.md) をご覧ください。

## 主な機能

| 分野 | OmaHatch が提供するもの |
|---|---|
| ディスプレイ | ネイティブ解像度・最大 120 Hz の Wayland デスクトップ（Mac の vsync に同期）。外部ディスプレイおよびウィンドウ／フルスクリーン切替（`⌃⌥⌘W`）に対応。 |
| グラフィックス | Venus と KosmicKrisp 経由の Vulkan 1.4、Zink 経由の OpenGL 4.6 を Mac の GPU 上で実行。 |
| 入力 | システムショートカットやメディアキーを含め全キーを Linux へ送信。トラックパッドもマルチタッチデバイスとして渡すため、スクロール・タップ・ジェスチャーを `libinput` でそのまま利用可能。 |
| 起動 | 1 秒未満でログイン画面へ到達。EFI と `systemd-boot` で専用ディスクから直接起動。 |
| ハードウェア | 音声出力、マイク、ネットワーク、バッテリー残量、蓋の開閉、スリープ、時刻・タイムゾーン同期。 |
| ストレージ | 必要に応じて拡張されるスパースディスクイメージ。Touch ID＋Mac キーチェーン（またはパスフレーズ）で解除できる LUKS2 暗号化に対応。 |
| 共有フォルダ | 選んだ Mac のフォルダを Linux の `/mnt/mac` 配下へマウント。 |
| クリップボード | テキストと画像のクリップボードを macOS と Linux 間で自動同期。 |
| ネットワーク | Linux 内で待ち受けているサーバーへ Mac の `localhost` からそのままアクセス可能。 |
| コマンドライン | Mac のターミナルから `underlay CMD` で Linux 内コマンドを実行可能。Linux からは `mac-open` で URL・共有ファイル・Mac アプリを開けます。 |
| デスクトップ統合 | Linux ランチャーからの Mac アプリ起動、Linux 通知の macOS 表示、MPRIS 経由のメディア操作、`sudo` / `polkit` の Touch ID 認証。 |
| マルチマシン | 独立した複数の Linux 環境を管理可能（同時起動は 1 台）。新規マシンは常に Omarchy デスクトップで構築。 |

### 既知の制限

- Linux 内からカメラは利用できません。
- 動画デコードのハードウェアアクセラレーションには未対応です。
- Touch ID による Linux スクリーンロッカーの解除には未対応です。

## 動作要件

- Apple Silicon 搭載 Mac
- macOS 26 以降
- 初回起動時の Omarchy 構築用インターネット接続

## インストール

1. [GitHub Releases](https://github.com/crewzusa0905/OmaHatch/releases) から `OmaHatch.dmg` をダウンロードします（ソースからのビルド手順は下記参照）。
2. DMG を開き、**OmaHatch** を「アプリケーション（Applications）」フォルダへドラッグします。
3. アドホック署名のため、初回起動時は macOS にブロックされます。以下のコマンドで隔離属性を外すか、**システム設定 → プライバシーとセキュリティ → このまま開く** から許可してください。

   ```sh
   xattr -dr com.apple.quarantine "/Applications/OmaHatch.app"
   ```

4. OmaHatch を起動し、初回セットアップ画面の案内に従います。公式リポジトリからまっさらな Omarchy 環境が自動で構築されます。

## 使い方

すべてのキー入力（`⌘Q` を含む）は Linux 側へ渡されます。OmaHatch 本体側で予約されているショートカットは `Control + Option + Command` を使う以下の 7 つのみです。

| ショートカット | 動作 |
|---|---|
| `⌃⌥⌘H` | macOS へ切り替える（再び OmaHatch を開くと Linux へ戻ります） |
| `⌃⌥⌘W` | フルスクリーンとウィンドウモードを切り替える |
| `⌃⌥⌘,` | OmaHatch の設定画面を開く |
| `⌃⌥⌘S` | Linux をサスペンドして macOS へ切り替える |
| `⌃⌥⌘R` | Linux を再起動する |
| `⌃⌥⌘Q` | Linux をシャットダウンして OmaHatch を終了する |
| `⌃⌥⌘F` | フレームレート表示（HUD）を切り替える |

`⌃⌥⌘` を押し続けると、画面上にこのショートカット一覧が表示されます。

設定画面からコマンドラインツールをインストールすると、Mac のターミナルから以下のように実行できます。

```sh
underlay                  # Linux のログインシェルを開く
underlay make -j8         # 単発コマンドを実行（終了コードも返却）
tar c . | underlay tar x  # 標準入出力パイプも双方向に対応
```

既存の Omarchy 環境の更新は、デスクトップメニューの **Update → Omarchy** またはゲスト内で `omarchy update` を実行します。

## ソースからのビルド

ビルドには Mac 側で Xcode Command Line Tools・Rust・Homebrew パッケージ、ゲスト用カーネルとパッケージ向けに Arch Linux ARM 環境が必要です。詳細は [docs/building.md](docs/building.md) を参照してください。

```sh
vendor/build.sh     # パッチ適用済みの libkrun・virglrenderer・KosmicKrisp をビルド
dist/dev-build.sh   # underlayd と OmaHatch アプリをビルド
```

## ドキュメント（英語）

| ドキュメント | 内容 |
|---|---|
| [Architecture](docs/architecture.md) | 構成要素、リポジトリレイアウト、各サブシステムの仕組み |
| [Building](docs/building.md) | ホスト・ゲストパッケージ・ディスクイメージ・アプリバンドルのビルド手順 |
| [Design decisions](docs/design.md) | 主な技術選定と検討した代替案 |
| [Security](docs/security.md) | ゲストとホスト間の信頼境界 |
| [Patches](docs/patches.md) | libkrun・virglrenderer・Mesa・Linux カーネルへのパッチ内容 |
| [Benchmarking](docs/benchmarking.md) | ベンチマーク計測ハーネスとスイート |

## ライセンス

Mac ホストアプリは GNU General Public License version 3（GPL-3.0）でライセンスされています。詳細は [LICENSE](LICENSE) をご覧ください。

他プロジェクト向けのパッチ群は各上流プロジェクトのライセンスに従います：`patches/libkrun` は Apache-2.0、`patches/mesa` および `patches/virglrenderer` は MIT、`guest/kernel` のカーネルパッチは GPL-2.0 です。

本アプリは [Underlay](https://github.com/seg6/underlay) をベースにした非公式ポートです。Omarchy、Underlay、Arch Linux、Arch Linux ARM、および Apple とは無関係の独立プロジェクトです。
