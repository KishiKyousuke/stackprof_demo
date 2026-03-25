---
name: stackprof-profiler
description: Use this skill when the user says an endpoint or process "is slow", "has performance issues", "needs profiling", or asks to "measure", "profile", or "benchmark" a Rails endpoint or method. Generates and executes a stackprof measurement script, then interprets the results to identify bottlenecks. Do NOT implement fixes — only measure and interpret.
version: 1.0.0
argument-hint: "[エンドポイント名] (例: GET /api/v1/posts)"
---

# stackprof プロファイリング Skill

Railsエンドポイントのパフォーマンスをstackprofで計測し、ボトルネックを特定して報告する。

## このSkillが発動する条件

- 「このエンドポイントが遅い」
- 「パフォーマンスを計測したい」
- 「どこがボトルネックか調べたい」
- 「プロファイリングしてほしい」

## 実行手順

### 1. 対象エンドポイントを確認する

ユーザーが対象を伝えていない場合は確認する。

### 2. 計測スクリプトを生成する

`tmp/profile_run.rb` を以下の内容で作成する（対象パスは置き換えること）：

```ruby
require_relative 'config/environment'
require 'stackprof'
require 'net/http'

puts "計測開始..."

profile = StackProf.run(mode: :wall, interval: 1000, raw: true) do
  10.times do
    Net::HTTP.get(URI('http://localhost:3000/api/v1/posts'))
  end
end

# テキスト形式で結果を表示（上位30件）
StackProf::Report.new(profile).print_text(false, 30)

# ダンプファイルを保存（flame graph用）
FileUtils.mkdir_p('tmp')
File.open('tmp/stackprof.dump', 'wb') do |f|
  Marshal.dump(profile, f)
end

puts "\n✅ ダンプ保存: tmp/stackprof.dump"
puts "🔥 flame graph生成: bundle exec stackprof --flamegraph tmp/stackprof.dump > tmp/flamegraph.html"
```

### 3. Railsサーバーが起動していることを確認する

起動していない場合は案内する：

```bash
bin/rails server -d -p 3000
```

### 4. 計測スクリプトを実行する

```bash
bundle exec ruby tmp/profile_run.rb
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
