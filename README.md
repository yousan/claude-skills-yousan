# claude-skill-search-console

[Claude Code](https://docs.claude.com/claude-code) 用の **Google Search Console スキル**。
ターミナル(と Claude Code セッション)からサーチコンソールの Search Analytics を手早く引けるようになります。

## できること

- クエリ / ページ / 国 / デバイス別のクリック・表示・CTR・順位
- 前月比(Month-over-Month)比較
- ページ URL → WordPress 投稿タイトル の結合(WP-CLI 経由)

詳細: [`skills/search-console/SKILL.md`](skills/search-console/SKILL.md)

## インストール

```bash
git clone https://github.com/yousan/claude-skill-search-console.git
cp -r claude-skill-search-console/skills/search-console ~/.claude/skills/
cp ~/.claude/skills/search-console/config.example.json ~/.claude/skills/search-console/config.json
# config.json を自分のサイト情報に書き換える
chmod +x ~/.claude/skills/search-console/scripts/*.sh
```

## 依存

- `gcloud` CLI([Google Cloud SDK](https://cloud.google.com/sdk/docs/install))
- `jq`
- `python3`
- `ssh`(ページタイトル結合機能を使う場合、WP-CLI が入ったリモートに繋げること)

## 初回セットアップ

1. Google Cloud プロジェクトを1つ選ぶ(= クォータプロジェクト)
2. そのプロジェクトで Search Console API を有効化
   ```bash
   gcloud services enable searchconsole.googleapis.com --project=<PROJECT_ID>
   ```
3. ADC を webmasters.readonly スコープで承認
   ```bash
   gcloud auth application-default login \
     --scopes="https://www.googleapis.com/auth/webmasters.readonly,https://www.googleapis.com/auth/cloud-platform"
   ```
4. `config.json` にサイトURL・プロジェクトID・(任意で)WP-CLI用SSHホスト等を記入

## 使い方の例

Claude Code セッション内で「サーチコンソールの上位ページ教えて」と頼むだけでスキルが起動します。
ターミナルから直接叩くこともできます。

```bash
~/.claude/skills/search-console/scripts/sc-query.sh --dim query --limit 10
~/.claude/skills/search-console/scripts/sc-compare.sh --dim total
~/.claude/skills/search-console/scripts/sc-query.sh --dim page --format json | \
  ~/.claude/skills/search-console/scripts/sc-join-titles.sh
```

## ライセンス

MIT
