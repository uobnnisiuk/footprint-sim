# 主2固定コミット 002c7db の再構成仕様（交付資料）

作成：2026-12-20（新A3改訂に伴うオーナー追加条件2の履行として追加）
位置づけ：主2（P5確定地図の主格子再測定）の対象コミット
`002c7dbeaddaf9fa5354c3ac28c000ccad024b23` は GitHub に push されていない
ローカルコミットであった。そのため、公開ソース＋本交付資料だけで当該
コミットをバイト同一に再構成できるよう、再構成に必要な情報の全てを
本書に収録する。再構成の成否は、出力 SHA が本書記載の固定対象 SHA と
一致するかで自己検証できる（一致しなければ再構成は失敗であり、主2を
実施してはならない）。

## 再構成パラメータ（機械可読ブロック）

```text
target_sha: 002c7dbeaddaf9fa5354c3ac28c000ccad024b23
tree: 15146d59a89a17939e16de8c5d194bed4f35092d
parent: 7ba906f1272620b6e1dccbb78068e83ff3b718a6
author_name: Muse (management)
author_email: muse@localhost
author_date: 1795675015 +0000
committer_name: Muse (management)
committer_email: muse@localhost
committer_date: 1795675015 +0000
source_commit: 49f3533c344ad5140757e6758dbfc9a3794488a6
message_rule: source_commit のコミットメッセージ全文そのまま（末尾の改行1つを含む。追加の空行は加えない）
```

訂正（2026-12-20、新A3実行時に実測で判明）：初版の message_rule
（「末尾空行1つを加えたもの」）は誤り。再構成 SHA が一致するのは
メッセージが「49f3533 のメッセージ全文＋末尾改行1つ」ちょうどの場合のみ
（`git log -1 --format=%B` の出力をそのまま使う形）。空行を1つ追加した
場合は SHA `f715e5697ee987a907eedd5c5249f83d08e03779` となり一致しない
（検証済みバリアント：改行0＝47363515…／改行1＝002c7db… 一致／
改行2＝f715e569…／改行3＝ec82824b…）。

## 各値の出所

- `tree`／`parent`／メッセージ：公開コミット `source_commit`
  （49f3533、GitHub 上に存在）から機械的に導出できる。2026-12-20 に
  GitHub API で当該コミットを取得し、tree が
  `15146d59a89a17939e16de8c5d194bed4f35092d`、parent が
  `7ba906f1272620b6e1dccbb78068e83ff3b718a6` であること、メッセージ全文を
  確認した。49f3533 はマージ済み系統（18ed7c5 等）と同一ツリーを持つ。
- メッセージの正確な形：公開 clone の中で
  `git log -1 --format=%B 49f3533c344ad5140757e6758dbfc9a3794488a6` の
  出力をファイルに保存したものが、そのまま（何も追加せずに）
  002c7db のメッセージとバイト一致する。
- `author_*`／`committer_*`：002c7db のコミットオブジェクトに記録されて
  いた値を、2026-12-20 の改訂作業時に読み取って本書へ転記した。これらの
  値の正しさは下記の自己検証（出力 SHA の一致）によって担保される。
  値が1バイトでも異なれば SHA は一致しない。
- `target_sha`：再現対象として 2026-11-28 以来の交付資料
  （Q6 棚卸し、S4 再現パッケージ、手順書 01）に一貫して記録されている
  固定値。本書の自己検証のアンカーである。

## 再構成手順（公開 clone の中だけで完結する）

```bash
# 前提：https://github.com/uobnnisiuk/footprint-sim.git の匿名 clone の中
git log -1 --format=%B 49f3533c344ad5140757e6758dbfc9a3794488a6 > msg.txt
# msg.txt には何も追加しない（末尾改行1つの状態が正しいバイト列）
NEW=$(GIT_AUTHOR_NAME='Muse (management)' GIT_AUTHOR_EMAIL='muse@localhost' \
      GIT_AUTHOR_DATE='1795675015 +0000' \
      GIT_COMMITTER_NAME='Muse (management)' GIT_COMMITTER_EMAIL='muse@localhost' \
      GIT_COMMITTER_DATE='1795675015 +0000' \
      git commit-tree 15146d59a89a17939e16de8c5d194bed4f35092d \
        -p 7ba906f1272620b6e1dccbb78068e83ff3b718a6 -F msg.txt)
# 自己検証：$NEW が 002c7dbeaddaf9fa5354c3ac28c000ccad024b23 と
# 一致しなければ abort。一致した場合のみ $NEW を checkout して主2を実施。
```

## 注意

- 本書は「未公開のローカル情報への依存」を解消するための資料である。
  再構成は、公開 clone と本書（交付資料）だけで完結しなければならない。
  ローカルに残る未 push のオブジェクトを直接参照した場合は、新A3の
  条件2違反として記録すること。
- tree が公開ツリーと一致するため、再構成コミットの内容（ファイル一式）は
  公開済みコミット 49f3533／18ed7c5 の内容と同一である。再構成が新たに
  導入する差分はコミットメタデータのみである。
