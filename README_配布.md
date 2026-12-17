# Yukimachi をサイトで配る手順

サイトからダウンロードした人が普通に開けるようにするには、Apple の「Developer ID」署名と「公証」が必要です。
最初の準備（1〜3）は一度だけ。そのあとは 4 のコマンドひとつで配布用ファイルができます。

## 1. Apple Developer Program に入る（年 12,980 円）

https://developer.apple.com/programs/ から登録します。審査に1〜2日かかることがあります。

## 2. 署名用の証明書を作る

1. Xcode を開き、メニューの **Xcode → Settings… → Accounts** で Apple ID を追加する
2. 追加したアカウントを選び **Manage Certificates…** を押す
3. 左下の **＋** から **Developer ID Application** を選ぶ

確認（1行以上出れば OK）:

```bash
security find-identity -v -p codesigning | grep "Developer ID Application"
```

チームID（10文字の英数字）は、表示された行の最後のカッコの中にあります。

## 3. 公証用の資格情報を保存する

1. https://account.apple.com の「サインインとセキュリティ」→「App 用パスワード」で、パスワードを1つ作る
2. ターミナルで次を実行し、聞かれたら 1 で作ったパスワードを入れる

```bash
xcrun notarytool store-credentials yukimachi-notary --apple-id あなたのAppleID --team-id チームID
```

## 4. 配布用ファイルを作る

```bash
TEAM_ID=チームID ./Tools/release.sh
```

`dist/Yukimachi.dmg` ができます。これをサイトに置けば完成です。
ダウンロードした人は DMG を開いて、Yukimachi を「アプリケーション」フォルダにドラッグすれば使えます。

## 新しい版を出すとき

`Yukimachi.xcodeproj` の `MARKETING_VERSION`（今は 1.0）を上げてから、4 をもう一度実行します。
