---
name: stackprof-profiler
description: Use this skill when the user says an endpoint or process "is slow", "has performance issues", "needs profiling", or asks to "measure", "profile", or "benchmark" a Rails endpoint or method. Reads the relevant controller/service code, extracts the logic into a rails runner script, executes it with stackprof, then interprets the results to identify bottlenecks. Do NOT implement fixes — only measure and interpret.
version: 2.0.0
argument-hint: "[エンドポイント名] (例: GET /api/v1/posts)"
---

# stackprof プロファイリング Skill

問題のあるRailsの処理をコードレベルで抽出し、`rails runner` でstackprofを使って計測・ボトルネックを特定する。

HTTPリクエスト経由ではなく、Railsの処理そのものを直接実行することで、Puma・ミドルウェア・ネットワークI/Oを除外した正確な計測を行う。

## このSkillが発動する条件

- 「このエンドポイントが遅い」
- 「パフォーマンスを計測したい」
- 「どこがボトルネックか調べたい」
- 「プロファイリングしてほしい」

## 実行手順

### 1. 対象エンドポイントを確認する

ユーザーが対象を伝えていない場合は確認する。

### 2. 対象のコードを読む

対象エンドポイントのコントローラー・サービス・モデルなど関連するコードを読み、計測対象の処理を把握する。

### 3. 計測スクリプトを生成する

`tmp/profile_run.rb` を作成する。`rails runner` で実行するためRailsの環境は自動でロードされる。

**ポイント：**
- コントローラーのアクションをそのまま呼ぶのではなく、処理の核心部分（モデル操作・サービス呼び出し等）を抽出して記述する
- 繰り返し回数はN+1など問題が顕在化しやすい100回程度を基本とする
- 実際のデータに近い条件で実行するため、DBのデータを活用する

```ruby
require 'stackprof'

# 【計測対象の処理をここに記述】
# 例: 対象エンドポイントで行われているクエリや処理を抽出
#
# profile = StackProf.run(mode: :wall, interval: 1000, raw: true) do
#   100.times do
#     Post.includes(:user).where(published: true).map(&:title)
#   end
# end

StackProf::Report.new(profile).print_text(false, 30)

FileUtils.mkdir_p('tmp')
File.open('tmp/stackprof.dump', 'wb') do |f|
  Marshal.dump(profile, f)
end

puts "\n✅ ダンプ保存: tmp/stackprof.dump"
puts "flame graph生成: bundle exec stackprof --flamegraph tmp/stackprof.dump > tmp/flamegraph.html"
```

### 4. 計測スクリプトを実行する

`rails runner` を使うことでRails環境がロードされた状態で直接実行できる。サーバーの起動は不要。

```bash
bin/rails runner tmp/profile_run.rb
```

### 5. 結果を解釈して報告する

以下の形式で報告する：

```
## stackprof 計測結果

### 時間を最も消費しているメソッド TOP5
1. [メソッド名] - [%] ([ファイル:行番号])
2. ...

### ボトルネックの特定
[最も重い処理の説明。どのファイルのどの行か。]

### 推測との乖離
[「N+1が原因と思いがちだが、実際は〜が原因だった」など]

### 改善の方向性
[修正方針のみ。実装はしない。]

### flame graphの確認
`tmp/flamegraph.html` をブラウザで開くと視覚的に確認できます。
```

## 重要な制約

- **改善の実装は絶対にしない**。このSkillの役割は「計測と解釈」のみ
- 推測ではなく計測結果に基づいて報告すること
- HTTPリクエスト経由（Net::HTTP等）は使わない。`rails runner` で処理を直接実行すること
