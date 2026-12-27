<p align="center">
  <img src="docs/icon.png" width="128" alt="Yukimachi のアイコン">
</p>

<h1 align="center">Yukimachi</h1>

<p align="center">打つたびに、雪が降る。<br>雪の町で書く、静かなテキストエディタ（macOS）</p>

---

## できること

- **打つと、雪が降る** — 一文字ごとに画面の上から雪がひらひら。改行するとたくさん降ります
- **タイプライターの音** — 「カタッ」という打鍵音と、改行の「チーン、ガシャン」
- **雨にもできる** — ぽつぽつという雨音と、ときどき「ぽちょん」と水滴の音が流れます
- **昼と夜** — 夜は紺色の空になって、町の窓にうっすら灯りがともります
- **自動で降らせる** — 打っていないときも、静かに降り続けます
- **書く場所を自由に** — 左上の「と右下の」をドラッグして、書く範囲を変えられます
- **自動保存** — 書いた文章は打つたびに保存。⌘S でテキストファイルにも保存できます

音も、町並みも、アイコンも、すべてコードの中で作っています（音声ファイルや画像素材は使っていません）。

## ダウンロード

[Releases](../../releases/latest) から `Yukimachi.zip` をダウンロードしてください。macOS 14 以降（Apple シリコン / Intel）。

Apple の有料の署名を受けていないため、**はじめて開くときだけ** Mac が確認の画面を出します。
一度開こうとしたあと、**システム設定 → プライバシーとセキュリティ** のいちばん下にある **「このまま開く」** を押してください。
くわしい手順は配布ページ（`docs/index.html`、GitHub Pages で公開）にあります。

## 操作

| キー | すること |
| --- | --- |
| ⌘ S | テキストファイルとして保存（2回目からは同じファイルに上書き） |
| ⌘ ⇧ S | 別の名前で保存 |
| ⌘ ＋ ／ ⌘ − | 文字を大きく／小さく |
| ⌘ 0 | 文字の大きさを元に戻す |
| ⌃ ⌘ F | 全画面にする／やめる |

## 自分でビルドする

1. Xcode（16 以降）で `Yukimachi.xcodeproj` を開く
2. ⌘R で実行

コマンドでビルドする場合:

```bash
xcodebuild -project Yukimachi.xcodeproj -scheme Yukimachi -configuration Release build
```

## フォルダの中身

| 場所 | 中身 |
| --- | --- |
| `Yukimachi/` | アプリのソースコード（SwiftUI） |
| `Yukimachi/KeySound.swift` | タイプライターの音の合成 |
| `Yukimachi/Ambience.swift` | 雨音と水滴の音の合成 |
| `Yukimachi/SnowView.swift` | 雪・雨・水しぶき |
| `Yukimachi/CityscapeView.swift` | 影絵の町並みと窓の灯り |
| `docs/` | 配布ページ（GitHub Pages） |
| `Tools/make_icon.swift` | アイコンを描くスクリプト |
| `Tools/package_free.sh` | 配布用の zip を作るスクリプト |
| `Tools/release.sh` | Apple の署名・公証つきで配るとき用（[README_配布.md](README_配布.md)） |

姉妹アプリ：[Yukimachi Bunko](https://github.com/crp45dy5w2-bit/YukimachiBunko)（読む）、[Yukimachi Timer](https://github.com/crp45dy5w2-bit/YukimachiTimer)（はかる）、[Yukimachi Monitor](https://github.com/crp45dy5w2-bit/YukimachiMonitor)（見る）、[Yukimachi Chord](https://github.com/crp45dy5w2-bit/YukimachiChord)（弾く）、[Yukimachi Tantei](https://github.com/crp45dy5w2-bit/YukimachiTantei)（さがす）、[Yukimachi Kissa](https://github.com/crp45dy5w2-bit/YukimachiKissa)（話す）、[Yukimachi Kamenoko](https://github.com/crp45dy5w2-bit/YukimachiKamenoko)（眺める）、[Yukimachi Yozora](https://github.com/crp45dy5w2-bit/YukimachiYozora)（見上げる）、[Yukimachi micro.](https://github.com/crp45dy5w2-bit/YukimachiMicro)（のぞく）、[Yukimachi cosmos.](https://github.com/crp45dy5w2-bit/YukimachiCosmos)（見届ける）、[Yukimachi atom.](https://github.com/crp45dy5w2-bit/YukimachiAtom)（くっつける）、[Yukimachi quanta.](https://github.com/crp45dy5w2-bit/YukimachiQuanta)（そそぐ）、[Yukimachi Law](https://github.com/crp45dy5w2-bit/YukimachiLaw)（引く）、[Yukimachi Drive](https://github.com/crp45dy5w2-bit/YukimachiDrive)（歪ませる）

## ライセンス

[MIT License](LICENSE)

---

<p align="center"><sub>POWERED BY CLAUDE CODE</sub></p>
