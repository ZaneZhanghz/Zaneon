<div align="center">

<h1>Zaneon</h1>

> **Zaneon is a fork of [Bettbox](https://github.com/appshubcc/Bettbox) (GPL-3.0)**, itself based on [FlClash](https://github.com/chen08209/FlClash) and powered by the [Mihomo](https://github.com/MetaCubeX/mihomo) core. All credit for the underlying work goes to the upstream projects; see [Acknowledgments](#acknowledgments).

<p><strong>Another Better Network Toolbox</strong> — 軽量かつ高性能なクロスプラットフォーム Mihomo ルーティング＆DNS デバッグツール</p>

<p>
  <a href="https://github.com/ZaneZhanghz/Zaneon/releases/latest"><img src="https://img.shields.io/github/v/release/ZaneZhanghz/Zaneon?style=flat-square&label=Release&labelColor=1f2328&color=238636" alt="Latest Release" /></a>
  <a href="https://github.com/MetaCubeX/mihomo/releases/latest"><img src="https://img.shields.io/github/v/release/MetaCubeX/mihomo?style=flat-square&label=Mihomo&labelColor=1f2328&color=6e40c9" alt="Mihomo Core" /></a>
</p>

<p>
  <a href="#features">主な機能</a> &nbsp;·&nbsp;
  <a href="#download">ダウンロード</a> &nbsp;·&nbsp;
  <a href="#faq">よくある質問</a> &nbsp;·&nbsp;
  <a href="#developer-guide">開発者ガイド</a> &nbsp;·&nbsp;
  <a href="#support-and-recommendations">サポート・おすすめ</a> &nbsp;·&nbsp;
  <a href="#acknowledgments">謝辞</a>
</p>

<p>
  <sub>
    <a href="../README.md">简体中文</a> &nbsp;/&nbsp;
    <a href="README_en.md">English</a> &nbsp;/&nbsp;
    <a href="README_ru.md">Русский</a> &nbsp;/&nbsp;
    <a href="README_fa.md">فارسی</a> &nbsp;/&nbsp;
    <strong>日本語</strong> &nbsp;/&nbsp;
    <a href="README_ko.md">한국어</a>
  </sub>
</p>

<br />

<img src="../snapshots/home.jpg" alt="Zaneon デスクトップ・モバイルプレビュー" width="100%" />

</div>

<br />

<a id="features"></a>
## 主な機能

<table>
  <tr>
    <td width="50%" valign="top">
      <p><strong>安定したパフォーマンス・すぐに使える</strong></p>
      <ul>
        <li>充実した権限処理、TUN モード、マネージドルーティングを標準搭載し、インストール直後から利用可能</li>
        <li>メモリと消費電力を徹底最適化：モバイルはネイティブ・コールドスタート、Doze、スマート自動起動/停止に対応；デスクトップは低負荷で常駐</li>
        <li>設定の解析と検証をコア側で処理して UI をブロックせず、過酷なネットワーク環境への耐障害性と二重検証により長期安定稼働を実現</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>マルチデバイス同期＆高度なカスタマイズ</strong></p>
      <ul>
        <li>WebDAV 暗号化バックアップ＆同期、複数プロファイルの統合、パラメータ・ノード・ルールのビジュアル編集に対応し即座に反映</li>
        <li>自由に組み替えられるモジュラー式ホームウィジェット、全プラットフォームのタスクトレイからのプロキシグループ操作、グローバルショートカット</li>
        <li>Material 3 ダイナミックカラー、ピュアブラック、カスタム壁紙/アイコン/タイトル、多彩な速度測定アニメーション</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p><strong>オールインワンツール＆スクリプト拡張</strong></p>
      <ul>
        <li>初の独自ルール検索を内蔵、ストリーミング解除テスト、速度測定、DNS トレース、経路診断、STUN/NAT 判定、iPerf3 なども搭載</li>
        <li>Rust 製の高速 <code>Code_forge</code> エディタと高性能スクリプトエンジンを統合し、大規模な設定ファイルも軽快に処理</li>
        <li>外部 JavaScript 上書きスクリプトを<a href="#script-ui">グラフィカル UI スイッチへ自動連携</a>でき、高度なカスタマイズと手軽さを両立</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>プラットフォーム＆検証可能な安全性</strong></p>
      <ul>
        <li>デスクトップ ARM64 ネイティブ対応、旧 CPU 向け <code>Compatible</code> 互換版を継続提供、Android TV 大画面＆QR インポート完全対応</li>
        <li>Mihomo 上流コアに追従し Age 暗号化プロファイルをサポート；全プラットフォームで最小権限、広告なし、バックグラウンドでのデータ収集ゼロ</li>
      </ul>
    </td>
  </tr>
</table>

<br />

<a id="download"></a>
## ダウンロードとインストール

**[GitHub Releases](https://github.com/ZaneZhanghz/Zaneon/releases/latest)** からお使いのプラットフォーム向け最新パッケージをダウンロードしてください：

| プラットフォーム | 最小要件 | アーキテクチャ / ビルド | 備考 |
| :--- | :--- | :--- | :--- |
| **Windows** | Windows 8.1+ | `x64` / `arm64` | 権限設定内蔵インストーラ |
| **macOS** | macOS 12.0+ | `Apple Silicon` / `Intel` | `.dmg` インストーラ |
| **Linux** | Kernel 5.4+ | `x64` / `arm64` | 標準版および旧 CPU 向け `Compatible` 互換版 |
| **Android** | Android 7.0+ | `ARMv8` / `ARMv7` / `x86_64` / `Universal` | 現行端末は `ARMv8` を推奨 |
| **Android TV** | Android 7.0+ | `ARMv8` / `ARMv7` (32-bit) | TV リモコン操作に完全対応 |
| **HarmonyOS NEXT** | — | Android APK | [Droiton](https://harmonyos.cool/android-app) 経由で安定動作 |


<br />

<a id="faq"></a>
## よくある質問

<details>
<summary><strong>旧ハードウェア互換版と Android 動作環境</strong></summary>
<br />

- **Android**：Android 7.0 以上が必要です。バックグラウンドでの終了を防ぐため、十分なバックグラウンド実行権限を付与してください
- **旧型デスクトップ PC**：CPU が新しい命令セットに対応していない場合は、対応する `Compatible` 互換版を選択してください
- **セキュリティとプライバシー**：完全オープンソース・透明な CI/CD 自動ビルド、データ収集は一切ありません

</details>

<details>
<summary><strong>デスクトップ権限と TUN 仮想ネットワークインターフェース</strong></summary>
<br />

- **Windows**：インストーラが管理者権限を自動処理するため、日常利用での再認証は不要です
- **macOS / Linux**：TUN モード有効化時にシステムダイアログでパスワードを入力して権限を付与してください
- **トラブルシューティング**：エラー時は他プロキシソフトとのポート競合を確認のうえ、Debug ログを添えて Issue をご報告ください

</details>

<details>
<summary><strong>macOS 初回起動時のセキュリティ警告について</strong></summary>
<br />

お使いのチップ（Intel / Apple Silicon）に合った `.dmg` をダウンロードし、Zaneon を `アプリケーション (Applications)` フォルダへドラッグしてください

[Apple 商用開発者証明書を未取得のため](https://support.apple.com/en-us/102445)、初回起動時は以下のいずれかの方法で開いてください：

1. **推奨**：`Finder → アプリケーション` で **Zaneon を右クリック → 開く** を選び、確認ダイアログで再度「開く」をクリック
2. **代替**：ブロックされた場合は `システム設定 → プライバシーとセキュリティ` から Zaneon の「このまま開く」をクリック

初回 TUN 有効化時はシステムパスワードを入力して仮想ネットワーク作成を許可してください

</details>

<details>
<summary><strong>サブスクリプション読み込み失敗時の確認</strong></summary>
<br />

- 読み込みに失敗する場合は、まずプロバイダの管理画面でサブスクリプション URL をリセットして再試行してください
- 改善しない場合はプロバイダ側でノード書式を確認し、クライアント側の不具合であれば Issue よりご報告ください

</details>

<br />

<a id="developer-guide"></a>
## 開発者ガイド

<details>
<summary><strong>ソースからのビルド（Windows の例）</strong></summary>
<br />

- **OS**：Windows 10 以降
- **必要環境**：`Git`、`Visual Studio`、`Flutter 3.47.x`、`Golang`、`Inno Setup`、`Rust`

```bash
# 依存関係の取得
flutter pub get

# Core のみビルド
dart .\setup.dart windows --arch amd64 --out core

# アプリ本体をビルド（--compatible で互換版を生成可能）
dart .\setup.dart windows --arch amd64 --out app --compatible
```

ビルド完了後、成果物は `dist/` ディレクトリに出力されます

</details>

<a id="script-ui"></a>
<details>
<summary><strong>カスタム上書きスクリプトの UI 連携</strong></summary>
<br />

Zaneon は外部 JavaScript 上書きスクリプトと内蔵 UI スイッチの連携に対応しています。AIsouler 氏の [MyClash](https://github.com/AIsouler/MyClash) を例に、スクリプト先頭へ以下を追記するだけで有効になります：

```js
const Compatible_With_Bettbox = { ruleOptionsEnable: true }; // legacy marker name, kept for script compatibility
```

ポリシーグループとその他の機能スイッチを分けたい場合は `policyGroupOptions` にグループ名を指定します。未指定のスイッチは自動的に「その他の設定」サブメニューへ分類されます（未指定または不一致の場合はフラット表示）：

```js
const Compatible_With_Bettbox = {
  ruleOptionsEnable: true,
  // ruleOptionsEnable 内のキー名と完全一致させる必要があります
  policyGroupOptions: ['🚀 节点选择', '🛑 广告拦截'],
};
```

</details>

<br />

<a id="support-and-recommendations"></a>
## サポート・おすすめ

Zaneon is developed in the open at [github.com/ZaneZhanghz/Zaneon](https://github.com/ZaneZhanghz/Zaneon). Bug reports and feature requests are welcome in [Issues](https://github.com/ZaneZhanghz/Zaneon/issues). Zaneon carries no affiliate/referral links and no donation addresses; any such links in older copies belong to upstream Bettbox.

<br />

<a id="acknowledgments"></a>
## 謝辞


- **[Bettbox](https://github.com/appshubcc/Bettbox)**: Zaneon is a fork of Bettbox, licensed under GPL-3.0 — sincere thanks to the Bettbox authors and contributors
- **[FlClash](https://github.com/chen08209/FlClash)**：本プロジェクトは優れたオープンソースプロジェクト FlClash を原点としています。原作者の先駆的な取り組みに深く敬意を表します
- **[Mihomo](https://github.com/MetaCubeX/mihomo)**：強力で柔軟なプロキシコア
- **[Contributors](https://github.com/ZaneZhanghz/Zaneon/graphs/contributors)**：コード貢献、不具合報告、コミュニティ運営に協力いただいたすべての皆さまに感謝します

以下のオープンソースプロジェクトからの着想と参考に感謝します：[Zashboard](https://github.com/Zephyruso/zashboard)、[CMFA](https://github.com/MetaCubeX/ClashMetaForAndroid)、[Sparkle](https://github.com/xishang0128/sparkle)、[SFA](https://github.com/SagerNet/sing-box-for-android)、[HUSI](https://github.com/xchacha20-poly1305/husi)、[V2rayN](https://github.com/2dust/v2rayN)、[Bett-rules](https://github.com/appshubcc/bett-rules)

<br />

## Star History

<p align="center">
  <a href="https://www.star-history.com/?repos=ZaneZhanghz%2FZaneon&type=timeline&legend=top-left">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&theme=dark&legend=top-left" />
      <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
      <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
    </picture>
  </a>
</p>

## ライセンス

本プロジェクトは [GPL-3.0 License](../LICENSE) の下で公開されています
