# stackprof_demo

stackprofを使ったRailsパフォーマンスプロファイリングのデモアプリケーションです。
意図的にボトルネックを仕込んだAPIエンドポイントを計測・分析するために使用します。

---

## セットアップ手順

```bash
# 依存gemのインストール
bundle install

# データベースのマイグレーション
bin/rails db:migrate

# シードデータの投入（User: 50件, Post: 500件, Comment: 2500件）
bin/rails db:seed

# サーバー起動
bin/rails server
```

---

## エンドポイント

### GET /api/v1/posts

全Postの一覧をJSON形式で返します。

**レスポンス例:**

```json
[
  {
    "id": 1,
    "title": "Post Title 1",
    "slug": "post-a1b2c3d4e5f6g7h8",
    "valid_slug": true,
    "author": "User 3",
    "comment_count": 5
  }
]
```

---

## 仕込んだボトルネックの説明（発表者向け）

`app/controllers/api/v1/posts_controller.rb` の `index` アクションに2つのボトルネックを仕込んでいます。

### 囮ボトルネック: N+1クエリ

```ruby
posts = Post.all

result = posts.map do |post|
  author = post.user          # N+1: Postごとにユーザーをクエリ
  # ...
  comment_count: post.comments.count  # N+1: Postごとにコメント数をクエリ
end
```

- **問題**: `Post.all` で500件取得後、各Postに対して `post.user` と `post.comments.count` がそれぞれクエリを発行する
- **発行クエリ数**: 1 + 500 + 500 = 1001クエリ
- **解決策**: `Post.includes(:user, :comments)` に変更するか、`counter_cache` を使用する
- **特徴**: SQL発行ログを見れば一目瞭然で気づきやすい「囮」のボトルネック

### 本命ボトルネック: ループ内での正規表現コンパイル

```ruby
posts.map do |post|
  # 毎ループ(500回)で正規表現オブジェクトを新規生成・コンパイルしている
  valid_slug = post.slug.match(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/) ? true : false
end
```

- **問題**: `/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/` というリテラルはRubyのJITキャッシュが効かない文脈では毎回コンパイルされる。500回ループすれば500回コンパイルが走る
- **解決策**: 定数として事前に定義する

  ```ruby
  SLUG_PATTERN = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  def index
    posts.map do |post|
      valid_slug = post.slug.match(SLUG_PATTERN) ? true : false
    end
  end
  ```

- **特徴**: コードを一見しただけでは普通の正規表現マッチングに見える。N+1と違ってクエリログには現れないため、**stackprofなどのプロファイラを使わないと発見しにくい**点がポイント

---

## stackprofを使った計測方法

### 1. スクリプトから直接計測する

`script/profile.rb` を作成して実行します:

```ruby
# script/profile.rb
require_relative '../config/environment'

StackProf.run(mode: :cpu, out: 'tmp/stackprof.dump', interval: 100) do
  # プロファイルしたい処理
  posts = Post.all
  posts.map do |post|
    post.user
    post.slug.match(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/) ? true : false
    post.comments.count
  end
end
```

```bash
bin/rails runner script/profile.rb
```

### 2. ミドルウェアとして組み込む（リクエスト単位で計測）

`config/initializers/stackprof.rb` を作成:

```ruby
# config/initializers/stackprof.rb
if Rails.env.development?
  require 'stackprof'
  Rails.application.middleware.use StackProf::Middleware,
    enabled: true,
    mode: :cpu,
    interval: 1000,
    save_every: 5
end
```

サーバー起動後にリクエストを送ると `tmp/stackprof-*.dump` が生成されます。

### 3. 結果の確認

```bash
# テキスト形式でフレームグラフを表示
stackprof tmp/stackprof.dump --text

# 上位メソッドを表示
stackprof tmp/stackprof.dump --text --limit 20

# 特定メソッドの詳細（ソースアノテーション付き）
stackprof tmp/stackprof.dump --method 'Api::V1::PostsController#index'

# フレームグラフをHTMLで出力
stackprof tmp/stackprof.dump --flamegraph > tmp/flamegraph.html
open tmp/flamegraph.html
```

### 4. 実際にAPIを叩いて計測する手順

```bash
# 1. サーバーをミドルウェア設定で起動
bin/rails server

# 2. リクエストを送信（複数回叩くとサンプル数が増えて精度が上がる）
for i in $(seq 1 10); do curl -s http://localhost:3000/api/v1/posts > /dev/null; done

# 3. dumpファイルを確認
ls tmp/stackprof-*.dump

# 4. 結果を分析
stackprof tmp/stackprof-*.dump --text --limit 20
```

---

## データ構成

| モデル  | 件数   | 備考                              |
|---------|--------|-----------------------------------|
| User    | 50件   | name, email                       |
| Post    | 500件  | slug は `post-{hex8}` 形式        |
| Comment | 2500件 | 各Postに5件、belongs_to :post/:user |
