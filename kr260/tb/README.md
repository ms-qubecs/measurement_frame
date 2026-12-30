# kr260/sources のテストベンチ

`kr260/sources` の各モジュールに対応する自己判定型テストベンチです。
Vivado は不要で、Icarus Verilog と GHDL で実行できます。

## 実行方法

必要なもの: `iverilog`, `ghdl`, `make` (Icarus Verilog 11.0, GHDL 2.0.0 で確認)

```bash
$ cd kr260/tb
$ make                        # 全テストを実行
$ make tb_mff_sender          # 1つだけ実行
$ make tb_mff_sender DUMP=1   # 波形も出力 (build/tb_mff_sender.vcd、tb_top_* は .ghw)
$ make clean
```

`build/<テスト名>.log` には、シミュレーション実行時の標準出力と標準エラーが残ります。
コンパイル時のエラーや警告は端末にだけ表示され、ログには入りません。
ログは実行のたびに最初に消すので、コンパイルに失敗した場合はログが残りません。

## 合否の判断方法

**`make` の終了コードが 0 なら合格、0 以外なら不合格です。**
全テストが合格すると、最後に `all testbenches passed` と表示されます。
途中で不合格があっても残りのテストは実行され、最後に `FAILED: <テスト名> ...` と表示されます。

各テストの出力は次のとおりです。

| 出力 | 意味 |
|---|---|
| `TB_PASS <テスト名> (N checks)` | 合格。N 個の比較がすべて一致した |
| `[ERROR] <時刻>: <項目>: actual=... expected=...` | 比較の不一致。actual が DUT の出力、expected が期待値 (16進) |
| `TB_FAIL <テスト名> (M errors / N checks)` | 不合格。M 個の比較が不一致 |
| `TB_FAIL timeout` | 不合格。200,000 クロック以内に終了しなかった (SystemVerilog のテストのみ) |

- Makefile は、シミュレータの終了コードが 0 で、かつログに `TB_PASS` があるときだけ合格とします。
  コンパイルエラーや、`TB_PASS` を表示した後の異常終了も不合格です。
- 比較 (`check_eq`) は X/Z も区別します。期待値は確定した値なので、比較するビットに X か Z があれば不一致になります。
  比較していない信号やビットの X/Z は検出しません。
- `ether_sink.sv` を使うテストは、送信ハンドシェイク (ack の次のクロックから en、フレーム中は req=0) も
  監視します。req と en の X/Z も違反とします。違反は `protocol errors` の不一致として不合格になります。
- iverilog の `Port ... expects 1 bits, got 32` という警告は、RTL が `.ena(1)` のように幅なし定数を
  接続しているためのもので、合否には影響しません。

## テストの内容

| テスト | 対象 | 確認する内容 |
|---|---|---|
| `tb_resetgen` | `resetgen.v` | 電源投入時のリセット、解除までのクロック数 (`RESET_NUM`+2)、`reset_n` による再リセットとカウントのやり直し |
| `tb_config_memory_wrapper` | `config_memory_wrapper.v` | メモリが 0 のときのデフォルト値、一部だけ設定した場合、全 8 ポートと VERSION の読み込み、リセット後の値の保持 |
| `tb_ctrl_upl_parser` | `ctrl_upl_parser.sv` | 全コマンド (E00000, E10000〜E10006) と未知コマンドの応答、出力信号、副作用がないこと、内部カウンタの開始・停止・再開の値、応答 ack の遅延 |
| `tb_dummy_sender_frame_fifo` | `dummy_sender_frame_fifo.sv` | FWFT 動作、順序、full/empty、full 時の書き込み破棄、ランダムな同時読み書き、リセットによる破棄 |
| `tb_dummy_sender_storage` | `dummy_sender_storage.sv` | 両ポート・別クロックでの全 2048 ワードの読み書き、読み出しレイテンシ 2、write_first、`ena` |
| `tb_mff_sender_storage` | `mff_sender_storage.sv` | 全 4096 ワードの読み書き、任意のアドレスからの連続 2 ワードの毎サイクル読み出しと折り返し、読み出しレイテンシ 2 |
| `tb_eval_latency_sender` | `eval_latency_sender.sv` | ペイロード長 (最小 24 バイト、ビート境界の前後、1464 バイト) ごとのビート数・長さ・ヘッダ・パディング、tick_counter、入力のラッチ、busy 中や押し続けた kick の扱い、連続送信 (`repeat_run`)、フレーム間隔 (`gap_value`+1) と途中での変更 |
| `tb_mff_receiver` | `mff_receiver.sv` | 全フィールドの抽出、1 フレームにつき 1 回の `mff_valid`、フレーム長 5〜12 ビート、EtherType による選別、1 クロック間隔の連続受信、受信中のリセット |
| `tb_mff_sender_etherout` | `mff_sender_etherout.sv` | ペイロード長 (1〜48 バイト、985〜1000 バイト) と奇数・偶数アドレスごとの内容・長さ・ビート数 (フレームが途切れないこと)、アドレスの折り返し、マスク、tick_counter、ack の遅延、連続送信の順序と間隔 (`wait_const`+1、最小 7)、リセットによる破棄、送信中のリセット |
| `tb_mff_sender` | `mff_sender.sv` | ストレージの読み書き、ラウンド数、step ID、可変長のペイロードとアドレス、不正な長さ、送信中の設定変更、4096 ワードを超える循環読み出し、FIFO の段数を超える 1000 フレームの送信、マスク、ラウンド間隔 (`sender_measure_wait_const`+5)、round_num=0、busy 中の kick、`mff_sender_reset` |
| `tb_mff_sender_wrapper` | `mff_sender_wrapper.sv` | UDP コマンドによる書き込み・設定・kick から Ethernet フレーム出力までの一連の動作 |
| `tb_top_kr260_mff_eval_latency` | `top_kr260_mff_eval_latency.vhd` | サブモジュールをスタブにした、結線とトップ自身の動作 (VIO の値の変換、宛先による送信の有効化、step ID、tick_counter)。リセットの分配、UDP0 と `ctrl_upl_parser` の接続、UDP1 のループバック、Ethernet/snoop の接続、定数 |
| `tb_top_kr260` | `top_kr260_mff_sender.vhd` | サブモジュールをスタブにした、結線とトップ自身の動作 (VIO によるネットワーク設定の切り替え、tick_counter)。リセットの分配、UDP0/UDP1/Ethernet/snoop/XGMII の接続、定数 |

## ファイル構成

| ファイル | 内容 |
|---|---|
| `tb_*.sv`, `tb_top_*.vhd` | テストベンチ |
| `tb_util.svh` | クロック、比較 (`check_eq`)、合否表示、タイムアウト |
| `frame_check.svh` | `mff_sender` が送るフレームの比較 |
| `ether_sink.sv` | Ethernet 送信インターフェースの受け側。ack を返し、フレームを記録する |
| `upl_host.sv` | UDP コマンドの送信と応答の受信 |
| `models/xpm_models.sv` | XPM の FIFO とメモリの簡易モデル |
| `models/ip_models.sv` | `config_memory` のモデルと、ILA の空モジュール |
| `models/top_kr260_stubs.vhd` | 2 つのトップモジュールが使う全コンポーネントのスタブ |

`models/` は実物の XPM や IP と名前が衝突するため、Vivado のプロジェクトには追加しないでください。

## このテストで確認できないこと

- XPM と IP は簡易モデルです。実物とはフラグの遅延やリセット中の挙動などが異なる可能性があります。
- `tb_top_*` ではサブモジュールがすべてスタブです。e7UDPIP や 10G Ethernet を含む動作は確認しません。
- `USER_LED` は確認しません。カウンタに初期値がなく、シミュレーションでは不定値になるためです。
- 論理シミュレーションのみで、タイミングや CDC は対象外です。

## 既知の挙動

テスト作成時にシミュレーションで確認した、注意が必要な RTL の挙動です。
合否との関係は項目ごとに異なります。

| 項目 | 合否の対象か |
|---|---|
| 1. E00000 の余分なデータ | 対象外 |
| 2. 内部カウンタの開始時点 | **対象。** 応答の送信完了を基準に、開始・停止・再開の値を判定する。応答の ack が 200 クロック遅れる例は対象外 |
| 3. MEM_READ の下位 64 ビット | 対象外 (上位 64 ビットは対象) |

2 の挙動を RTL で変更した場合は、`tb_ctrl_upl_parser.sv` の期待値も変更してください。

1. **E00000 (all reset) に 2 ビート目のデータがあると誤動作する** (`ctrl_upl_parser.sv`)。残りのデータを次の
   UDP ヘッダと解釈し、不正な宛先に E100FF を応答します。テストでは 1 ビートのデータで送っています。
2. **内部カウンタは kick の時点ではなく、kick への応答の送信完了後に始まる** (`ctrl_upl_parser.sv`)。
   kick から STOP_TIMER の受信まで 312 クロックでも、応答の ack が 200 クロック遅れると結果は 105 でした。
3. **MEM_READ の応答の下位 64 ビットは未接続** (`mff_sender_wrapper.sv`)。シミュレーションでは Z になるため、
   上位 64 ビットだけを比較しています。
