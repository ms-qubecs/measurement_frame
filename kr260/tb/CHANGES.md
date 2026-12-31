# テストベンチの変更履歴

新しい変更を上に書きます。

## mff_sender: 時刻カウンタの削除と debug_tick

ペイロードの後ろの時刻カウンタをなくし、フレーム長を max(64, 36 + N) バイトにしました。
`debug_tick` のときは、Step ID の上位 32 ビットが時刻カウンタになります。

- `frame_check.svh`: 長さとビート数を新しい形式で確認し、ペイロードの後ろがすべて 0 であることを確認する
- `tb_mff_sender_etherout.sv`: `debug_tick` がフレームごとに反映されることを確認する
- `tb_mff_sender.sv`: Step ID の下位 32 ビットが続くこと、送信中の `debug_tick` の変更が次の kick から有効なことを確認する
- `tb_mff_sender_wrapper.sv`, `tb_ctrl_upl_parser.sv`: `E10002` による設定と応答、予約ビットが無視されることを確認する
- 長さやビート数の境界の誤り、`debug_tick` の取り込みの誤りなど、RTL にわざと入れた 8 種類の不具合が、すべて不合格になることを確認しました。

## mff_sender: データメモリの URAM 化

データメモリを 262144 ワードに広げ、読み出しのレイテンシが 2 から 10 になりました。内容は [UPDATE.md](../UPDATE.md) を参照してください。

- `tb_dummy_sender_storage.sv` と、XPM のメモリのモデルを削除しました。URAM のメモリは `tb_mff_sender_storage.sv` で確認します。
- `tb_mff_sender_storage.sv`, `tb_mff_sender_etherout.sv`, `tb_mff_sender.sv` は、262144 ワード全体を使います。
  `tb_mff_sender.sv` は、1000 バイトのフレームを 2100 個送り、アドレスの折り返しまで確認します。
- `tb_mff_sender_etherout.sv` に、ack が遅れて先読みのバッファが満杯になるテストを追加しました。
- `tb_mff_sender_wrapper.sv` は、アドレスの 18 ビットがすべて有効なことを、UDP コマンドで確認します。
- `tb_ctrl_upl_parser.sv` のメモリのレイテンシを 10 にしました。
- 処理が長くなるため、タイムアウトを 5000000 クロックに延ばしました。
- 先読みの遅れ、バッファの不足とあふれ、アドレスの幅の不足など、RTL にわざと入れた 11 種類の不具合が、すべて不合格になることを確認しました。

## ctrl_upl_parser: 版の取得 (E10007)

設計の種類、版番号、build ID を返すコマンド `E10007` を追加しました。

- `tb_ctrl_upl_parser.sv`: 応答の内容を比較する。build ID は Makefile の `-DBUILD_ID_HEX` で与える
- `tb_mff_sender_wrapper.sv`: 設計の種類が 1 で、build ID を与えないとき FFFFFFFF になることを確認する
- `tb_top_kr260_mff_eval_latency.vhd`: 設計の種類が 2 であることを確認する

## mff_sender: 可変長のペイロード

ペイロードを `num_info` x ceil(`num_qubits` / 8) バイト (1〜1000) の可変長にしました。
範囲外の設定では、kick しても何も送りません。64 量子ビット x 1 ビットのフレームの形式は、変更前と同じです。

### RTL の変更

| ファイル | 変更内容 |
|---|---|
| `mff_sender_storage.sv` | 追加。64 ビット x 4096 ワードのメモリ。偶数・奇数アドレスの 2 バンクで、連続する 2 ワードを毎サイクル読む |
| `dummy_sender_storage.sv` | 1 バンク分の 2048 ワードに変更 |
| `mff_sender.sv` | ペイロード長とアドレスの計算を追加。FIFO が full の間は生成を待ち、フレームが欠落しないようにした |
| `mff_sender_etherout.sv` | FIFO にはヘッダとアドレスだけを入れ、ペイロードは送信時にメモリから途切れずに読む |

- FIFO の幅 (352 ビット) と ILA の構成は変えていません。
- フレームの間隔 (前のフレームの終わりから次の req まで) は `wait_const`+1 クロックですが、メモリの先読みのため最小で 7 クロックです。
- kick あたりのデータが 4096 ワードを超えると、アドレスが 0 に戻ります (変更前は 128 ワード)。

### テストの変更

- `tb_mff_sender_storage.sv` と、フレームを比較する `frame_check.svh` を追加しました。
- `tb_mff_sender_etherout.sv`, `tb_mff_sender.sv`, `tb_mff_sender_wrapper.sv` に、可変長のテストを追加しました。
- FIFO の full を無視する、最後のワードの未使用バイトを消さない、フレームの途中で en が 0 になるなど、
  RTL にわざと入れた 11 種類の不具合がすべて不合格になることを確認しました。

Vivado の合成ではタイミング違反はありません。実機でも 8, 39, 1000 バイトのペイロードで確認しました。結果は [UPDATE.md](../UPDATE.md) を参照してください。

## MFF の送信元 MAC アドレス

`top_kr260` と `top_kr260_mff_eval_latency` の MFF の送信元は、UDP IP の MAC アドレス (`MyMacAddr`、初期値 00:1B:1A:FF:FF:00) と同じです。VIO で変更すると、MFF の送信元も変わります。

`tb_top_kr260.vhd` と `tb_top_kr260_mff_eval_latency.vhd` は、初期値と VIO で変更した値の両方で確認します。

## eval_latency_sender: フレーム長の確認

UDP IP に渡す長さは、FCS を含まない 36 + ペイロード長です。

| ファイル | 変更内容 |
|---|---|
| `tb_eval_latency_sender.sv` | 長さが 36 + ペイロード長であることと、長さの分のデータがビートに収まることを比較する |
| `tb_mff_sender_etherout.sv` | 長さが FCS を含まないことをコメントに書く |

KR260 の実機でも確認しました (tcpdump の表示)。

- ペイロード 32 バイト: 長さ 68。連続送信の 20 フレームで、step ID は連番、間隔はすべて 16392 サイクル
- ペイロード 38 バイト: 長さ 74

## テストベンチのレビュー結果への対応

レビューで見つかった、テストの見逃しと文書の誤りを修正しました。RTL は変更していません。比較の基準は `main` (1ca7bbd) です。

### テストの変更

「検出を確認した不具合」は、RTL にわざと入れた不具合です。どれも変更前のテストでは見逃し、変更後は不合格になります。

| ファイル | 変更内容 | 検出を確認した不具合 |
|---|---|---|
| `tb_mff_receiver.sv` | 受信中のリセットを、正常なフレームの 1〜5 ビート目の後でそれぞれ試す | リセットで状態が戻らない |
| `tb_mff_receiver.sv` | 連続受信の 10 フレームすべての内容と順序を比較する | 4 番目のフレームのペイロードが壊れる |
| `tb_ctrl_upl_parser.sv` | GET_RESULT の応答のビート数と UDP ヘッダも比較する | 応答が 2 ビートで終わる、長さの値が違う |
| `tb_mff_sender_wrapper.sv` | コマンドの応答のビート数と UDP ヘッダも比較する | 応答のヘッダが壊れる |
| `tb_eval_latency_sender.sv` | 連続送信の 3 フレーム目も比較する (設定は変更前後のどちらか一方で揃っていること) | 3 フレーム目の num_info だけが壊れる |
| `tb_mff_sender.sv` | ラウンド間隔を 0, 1, 10, 100, 255, 256, 1000 で、フレームの生成時刻で確認する | 待ち時間の上位ビットが欠ける |

このほか、次の変更をしました。

- `upl_host.sv`: コマンドの送信前に、前回の応答を X で消す
- `ether_sink.sv`: req と en の Z も違反とする (これまでは X のみ)
- `Makefile`: 実行のたびに古いログを消す
- `README.md`: 既知の挙動と合否の関係、X/Z の扱い、トップのテストの内容、ログの範囲の説明を修正

### 実行結果の比較

| テスト | 変更前 (`main`) | 変更後 |
|---|---|---|
| `tb_ctrl_upl_parser` | 合格 (230) | 合格 (240) |
| `tb_eval_latency_sender` | 合格 (501) | 合格 (531) |
| `tb_mff_receiver` | 合格 (106) | 合格 (231) |
| `tb_mff_sender` | 合格 (1482) | 合格 (1817) |
| `tb_mff_sender_wrapper` | 合格 (341) | 合格 (419) |
| その他の 7 テスト | 合格 | 合格 (ログも一致) |

## eval-latency-sender: 宛先 MAC アドレスの設定

`top_kr260_mff_eval_latency.vhd` の宛先 MAC アドレスを、`top_kr260` と同じ UDP コマンド `E10003` で
設定できるようにしました。比較の基準は `main` (eeaf3c0) です。

### RTL の変更

- UDP のポート 0 に `ctrl_upl_parser` をつなぎました。ポート 0 のループバックはなくなりました
  (ポート 1 はループバックのままです)。
- ビルド時に宛先を決める generic の `DESTINATION_ADDR` は廃止しました。
- 宛先が 0 の間 (リセット後、未設定のとき) は、VIO の `kick` と `repeat_run` を無効にします。
  これらを 1 にしたまま宛先を設定すると、その時点で送信が始まります。
- `E10003` 以外のコマンドには応答しますが、送信には影響しません。kick なども VIO で操作します。

### 実行結果の比較

| テスト | 変更前 (`main`) | 変更後 |
|---|---|---|
| `tb_top_kr260_mff_eval_latency` | 合格 (411) | **合格 (868)** |
| その他の 11 テスト | 合格 | 合格 (ログも一致) |

比較の数が増えたのは、`ctrl_upl_parser` との接続と、宛先による送信の有効化のテストを加えたためです。
`models/top_kr260_stubs.vhd` には `ctrl_upl_parser` のスタブを加えました。

## eval-latency-sender での変更

`eval_latency_sender.sv` に連続送信とフレーム間隔の機能を加え、これを使うトップモジュール
`top_kr260_mff_eval_latency.vhd` を追加したことによる変更です。
比較の基準は `main` (ced2e10) です。

### まとめ

- **`tb_eval_latency_sender` の比較の数が 287 から 501 に増えました。** テストを追加したためで、
  不合格や従来の動作の変化によるものではありません。
- `tb_top_kr260_mff_eval_latency` を追加し、テストは 11 本から 12 本になりました。
- ほかの 10 テストの結果は変わらず、ログも一致しました。

### RTL の変更 (`eval_latency_sender.sv`)

| 追加したポート | 動作 |
|---|---|
| `repeat_run` | 1 の間、kick なしでフレームを送り続ける。0 にすると、送信中のフレームを終えて止まる |
| `gap_value` | フレーム終了後の待ち時間。次のフレームの req までの間隔は `gap_value`+1 クロック |

- `repeat_run`=0, `gap_value`=0 のときの動作は、変更前と同じです。
- 入力 (step_id など) は、連続送信中もフレームごとに取り込まれます。step ID は自動では増えません。
- `num_info` の名前は、`rename-control-params` での変更後のものに合わせています。

### テストの変更 (`tb_eval_latency_sender.sv`)

新しいポートを接続しました。従来のテストは `repeat_run`=0, `gap_value`=0 で実行し、項目と期待値は変えていません。
追加した確認は次のとおりです。

- kick なしで連続送信が始まり、フレームの内容が正しいこと
- フレーム間隔が `gap_value`+1 クロックであること (`gap_value` = 0, 1, 10, 100)
- 入力の変更が後続のフレームに反映されること
- 連続送信中は busy が 1 のままであること
- `repeat_run` を 0 にすると、送信中のフレームを終えて止まること
- 単発の kick でも、ギャップの間は busy が 1 で、kick が無視されること
- ギャップ中に `gap_value` を小さくすると、すぐに次のフレームが送られること

### 実行結果の比較

| テスト | 変更前 (`main`) | 変更後 |
|---|---|---|
| `tb_eval_latency_sender` | 合格 (287) | **合格 (501)** |
| `tb_top_kr260_mff_eval_latency` | なし | **合格 (411)** |
| その他の 10 テスト | 合格 | 合格 (ログも一致) |
| `make` の終了コード | 0 | 0 |

括弧内は比較 (check) の数です。

### ギャップの終了判定の修正

追加したテストの作成中に見つけた問題を修正しました。

- **問題:** 待ち時間の終了を `gap_counter == gap_value` で判定していたため、ギャップ中に `gap_value` を
  すでに数えた値より小さくすると一致せず、カウンタが 32 ビットで一周するまで
  (250MHz で約 17 秒) 次のフレームが送られませんでした。
- **修正:** 判定を `gap_counter >= gap_value` に変えました。小さくした場合は、ギャップがすぐに終わります。
  `gap_value` を途中で変えない場合の動作は変わりません。
- **確認:** ギャップ中に 100 から 10 へ変えるテストを追加しました。修正前の RTL では不合格、
  修正後は合格になります。

### トップモジュールの追加 (`top_kr260_mff_eval_latency.vhd`)

`top_kr260` の `mff_sender_wrapper` を `eval_latency_sender` に置き換えたものです。
UDP のポート 0 とポート 1 は、どちらもループバックです (ポート 0 は上記の変更で `ctrl_upl_parser` に接続)。

送信の制御には、`vio_0` のうち、このトップでは使わない 2 本を割り当てました。IP の変更は不要です。

| `vio_0` の出力 | 用途 | IP の初期値 |
|---|---|---|
| `probe_out0[15:0]` | `num_of_bytes` | 0x0020 (32 バイト) |
| `probe_out1[15]` | `kick` (立ち上がりで 1 フレーム) | 0 |
| `probe_out1[14]` | `repeat_run` | 0 |
| `probe_out1[13:0]` | `gap_value` | 0x00FA (250) |

| フィールド | 値 |
|---|---|
| 宛先 MAC アドレス | generic の `DESTINATION_ADDR` (デフォルトはブロードキャスト)。上記の変更で `E10003` による設定に変更 |
| 送信元 MAC アドレス | `top_kr260` と同じ。上記の変更で UDP IP の MAC アドレスに変更 |
| step ID | リセット後 0 から、1 フレームごとに 1 増える |
| device ID, #. of Information bits | 0, 1 |
| #. of Qubits | `num_of_bytes` x 8 |

`tb_top_kr260_mff_eval_latency.vhd` は、`tb_top_kr260` と同じくサブモジュールをスタブにしたテストです。
結線、VIO の値の変換、step ID を確認します。
このため `models/top_kr260_stubs.vhd` に `eval_latency_sender` のスタブを加え、
`Makefile` は GHDL のテストを複数扱えるようにしました。

## rename-control-params での変更

`main` (98a0751) に `rename-control-params` (3012b85) をマージしたときの、
テストベンチの変更点と実行結果の比較です。

### まとめ

- 信号名とパラメータ名の変更に合わせて、テストベンチの 5 ファイルを修正しました。
  テストの項目と期待値は変えていません。
- マージの前後で、全 11 テストが合格し、ログも完全に一致しました。
  テストの範囲では、RTL の動作に違いはありません。

### 名前の変更

`rename-control-params` は、制御パラメータの名前を MFF の仕様に合わせるブランチです。
UDP コマンドと MFF フレームの形式は変わりません。
テストベンチに影響したのは、次のポートとパラメータです。

| モジュール | 変更前 | 変更後 |
|---|---|---|
| `ctrl_upl_parser` | `frontend_id` | `device_id` |
| `ctrl_upl_parser` | `frontend_num` | `num_qubits` |
| `ctrl_upl_parser` | `field_len` | `num_info` |
| `eval_latency_sender` | `num_info_bits` | `num_info` |
| `mff_receiver` | `mff_num_of_qubits` | `mff_num_qubits` |
| `mff_receiver` | `mff_num_of_info` | `mff_num_info` |
| `mff_receiver` (パラメータ) | `MFF_HEADER_TYPE` | `MFF_ETHER_TYPE` |

このほか、`mff_sender`、`mff_sender_etherout`、`mff_sender_wrapper` の内部信号名なども変わりましたが、
テストベンチはこれらを参照していないため、対応は不要でした。

### テストベンチの変更

| ファイル | 変更内容 |
|---|---|
| `tb_ctrl_upl_parser.sv` | ポート名 |
| `tb_eval_latency_sender.sv` | ポート名 |
| `tb_mff_receiver.sv` | ポート名、パラメータ名、比較項目の表示名 (`MFF_ETHER_TYPE parameter`) |
| `models/top_kr260_stubs.vhd` | `mff_receiver` のスタブのポート名 |
| `tb_mff_sender_wrapper.sv` | コメントのみ |

### 実行結果の比較

Icarus Verilog 11.0 と GHDL 2.0.0 で、`make` を実行した結果です。
「修正なし」は、マージ後の RTL に `main` のテストベンチをそのまま使った場合です。

| テスト | マージ前 (`main`) | マージ後 (修正なし) | マージ後 (修正あり) |
|---|---|---|---|
| `tb_resetgen` | 合格 (6) | 合格 (6) | 合格 (6) |
| `tb_config_memory_wrapper` | 合格 (205) | 合格 (205) | 合格 (205) |
| `tb_ctrl_upl_parser` | 合格 (230) | **コンパイルエラー** | 合格 (230) |
| `tb_dummy_sender_frame_fifo` | 合格 (3399) | 合格 (3399) | 合格 (3399) |
| `tb_dummy_sender_storage` | 合格 (404) | 合格 (404) | 合格 (404) |
| `tb_eval_latency_sender` | 合格 (287) | **コンパイルエラー** | 合格 (287) |
| `tb_mff_receiver` | 合格 (106) | **コンパイルエラー** | 合格 (106) |
| `tb_mff_sender_etherout` | 合格 (359) | 合格 (359) | 合格 (359) |
| `tb_mff_sender` | 合格 (1482) | 合格 (1482) | 合格 (1482) |
| `tb_mff_sender_wrapper` | 合格 (341) | 合格 (341) | 合格 (341) |
| `tb_top_kr260` | 合格 (636) | **コンパイルエラー** | 合格 (636) |
| `make` の終了コード | 0 | 0 以外 | 0 |

- 括弧内は比較 (check) の数です。
- コンパイルエラーの原因は、すべて上記の名前の不一致です。
- マージ前とマージ後 (修正あり) では、`build/*.log` の内容が 11 個とも一致しました。
  ログには合否、比較の数、終了時刻 (一部のテスト) が含まれます。波形の比較はしていません。

### rename-control-params にあったテストベンチの扱い

ブランチ側にも、独立に作られた別の `kr260/tb/` がありました。14 ファイルが衝突したため、
`main` 側を採用し、ブランチ側のテストベンチは取り込んでいません。

ブランチ側にしかなかった次の機能は、このマージで失われます。必要なら 3012b85 から移植できます。

- `tb_top_kr260.sv`: `top_kr260` を GHDL で Verilog に変換し、実際のサブモジュールと組み合わせる統合テスト。
  現在の `tb_top_kr260.vhd` は、サブモジュールをスタブにした結線のみのテストです。

### 変わらない点

`README.md` の「既知の挙動」に書いた 4 項目は、このマージでは修正されていません。
該当する RTL の処理は変わっていないためです。
