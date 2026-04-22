# yousan-skills

[Claude Code](https://docs.claude.com/claude-code) 用のスキル集です。

## 収録スキル

### search-console

Google Search Console の Search Analytics をターミナルから手早く引くためのラッパー群。
- クエリ / ページ / 国 / デバイス別のクリック・表示・CTR・順位
- 前月比(Month-over-Month)比較
- ページ URL → WordPress 投稿タイトル の結合(WP-CLI 経由)

詳細: [`skills/search-console/SKILL.md`](skills/search-console/SKILL.md)

## インストール(ローカル利用)

スキルを個別に `~/.claude/skills/` 配下へ配置するのが一番手軽です。

```bash
git clone https://github.com/yousan/claude-skills-yousan.git
cp -r claude-skills-yousan/skills/search-console ~/.claude/skills/
cp ~/.claude/skills/search-console/config.example.json ~/.claude/skills/search-console/config.json
# config.json を自分のサイト情報に書き換える
chmod +x ~/.claude/skills/search-console/scripts/*.sh
```

## 依存

- `gcloud` CLI([Google Cloud SDK](https://cloud.google.com/sdk/docs/install))
- `jq`
- `python3`
- `ssh`(ページタイトル結合機能を使う場合、WP-CLI が入ったリモートに繋げること)

## 初回セットアップ(search-console)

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
4. `config.json` にサイトURL・プロジェクトID・(任意で)WP-CLI用SSHホストを記入

## ライセンス

MIT
