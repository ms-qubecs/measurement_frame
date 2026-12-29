# rename-control-params のマージによる違い

`main` (98a0751) に `rename-control-params` (3012b85) をマージしたときの、
テストベンチの変更点と実行結果の比較です。

## まとめ

- 信号名とパラメータ名の変更に合わせて、テストベンチの 5 ファイルを修正しました。
  テストの項目と期待値は変えていません。
- マージの前後で、全 11 テストが合格し、ログも完全に一致しました。
  テストの範囲では、RTL の動作に違いはありません。

## 名前の変更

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

## テストベンチの変更

| ファイル | 変更内容 |
|---|---|
| `tb_ctrl_upl_parser.sv` | ポート名 |
| `tb_eval_latency_sender.sv` | ポート名 |
| `tb_mff_receiver.sv` | ポート名、パラメータ名、比較項目の表示名 (`MFF_ETHER_TYPE parameter`) |
| `models/top_kr260_stubs.vhd` | `mff_receiver` のスタブのポート名 |
| `tb_mff_sender_wrapper.sv` | コメントのみ |

## 実行結果の比較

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

## rename-control-params にあったテストベンチの扱い

ブランチ側にも、独立に作られた別の `kr260/tb/` がありました。14 ファイルが衝突したため、
`main` 側を採用し、ブランチ側のテストベンチは取り込んでいません。

ブランチ側にしかなかった次の機能は、このマージで失われます。必要なら 3012b85 から移植できます。

- `tb_top_kr260.sv`: `top_kr260` を GHDL で Verilog に変換し、実際のサブモジュールと組み合わせる統合テスト。
  現在の `tb_top_kr260.vhd` は、サブモジュールをスタブにした結線のみのテストです。

## 変わらない点

`README.md` の「既知の挙動」に書いた 4 項目は、このマージでは修正されていません。
該当する RTL の処理は変わっていないためです。
