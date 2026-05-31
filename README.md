# MDViewer Lite

**超軽量な macOS 用 Markdown ビュワー。** Electron は使わず、ネイティブ AppKit + WKWebView で実装しているので、アプリ本体はごく小さく、起動も一瞬です。Apple 的にミニマムで、洗練されつつ柔らかい読書 UI を目指しました。

> ビュワーに徹した設計です。編集機能はありません — その代わり「正しく・美しく読む」ことに集中しています。

---

## 特長

- **正確な Markdown 解釈** — [marked](https://marked.js.org/) による GFM 対応（表・チェックリスト・打ち消し線・自動リンク）
- **柔らかい Apple 風 UI** — 半透明ブラーのツールバー、ゆとりある行間、ライト/ダーク自動切替
- **シンタックスハイライト** — [highlight.js](https://highlightjs.org/) でコードを色付け
- **ライブリロード** — 表示中のファイルを保存すると、スクロール位置を保ったまま自動更新
- **賢いリンク処理** — 外部リンクはブラウザ、ローカルの `.md` はアプリ内で開く
- **ローカル画像表示** — 相対パスの画像も安全に表示

## 使い方

| 操作 | ショートカット |
|------|----------------|
| ファイルを開く | <kbd>⌘O</kbd> またはドラッグ＆ドロップ |
| 文字を大きく / 小さく | <kbd>⌘ +</kbd> / <kbd>⌘ −</kbd> |
| 実際のサイズ | <kbd>⌘0</kbd> |
| 再読み込み | <kbd>⌘R</kbd> |
| プリント | <kbd>⌘P</kbd> |

### ビルド

```bash
./build.sh
open "MDViewer Lite.app"
```

`build.sh` が vendor ライブラリの取得・`template.html` の合成・`swiftc` でのコンパイル・`.app` の組み立て・アイコン生成・アドホック署名まで自動で行います。

## ライセンス

MIT License。詳細は [LICENSE](LICENSE) を参照してください。

### 使用しているライブラリ

本アプリは以下のオープンソースライブラリを同梱しています（それぞれのライセンスのもとで再配布）:

- [marked](https://marked.js.org/) — MIT License
- [DOMPurify](https://github.com/cure53/DOMPurify) — Apache-2.0 / MPL-2.0
- [highlight.js](https://highlightjs.org/)（GitHub テーマ CSS を含む）— BSD-3-Clause

## 書式の表示サンプル

### テキスト装飾

**太字**、*斜体*、~~打ち消し線~~、`インラインコード`、そして [リンク](https://www.apple.com)。
絵文字 😀 や全角の約物（「」、…）も読みやすく組まれます。

### リスト

- ネストした
  - 箇条書きも
    - きれいに字下げ
- 整然と並びます

1. 番号付きリスト
2. 二番目
3. 三番目

#### チェックリスト

- [x] 設計を決める
- [x] 実装する
- [ ] フィードバックを反映する

### 引用

> シンプルさは究極の洗練である。
>
> — レオナルド・ダ・ヴィンチ（とされる言葉）

### コードブロック

```swift
import Cocoa

// たった数行でウインドウを出す
let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.run()
```

```python
def greet(name: str) -> str:
    return f"こんにちは、{name}さん"

print(greet("世界"))
```

### 表

| 項目 | 内容 | 備考 |
|:-----|:----:|-----:|
| 言語 | Swift | ネイティブ |
| 描画 | WKWebView | 高速 |
| サイズ | 数百 KB | 超軽量 |

### 水平線

---

以上。これらがすべて、柔らかく読みやすく表示されていれば成功です。🎉
