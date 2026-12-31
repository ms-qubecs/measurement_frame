# KR260 動作確認クイックガイド

上から順にコピペして実行します。前半で送信設計 `top_kr260`、後半で遅延評価設計 `top_kr260_mff_eval_latency` を確認します。

- **端末A**: コマンドの実行用
- **端末B**: tcpdump 用 (止めるときは Ctrl+C)
- **Tcl Console**: Vivado (GUI) の下部にある Tcl Console

必要なもの: Vivado 2024.2.2、Ruby、Python 3、tcpdump、CMake と C/C++ コンパイラ (手順 3.5 用)、10G NIC のある PC、SFP+ ケーブル、JTAG (USB) 接続。
Vivado と 10G NIC が別の PC にある場合は、手順 1 と Tcl Console だけを Vivado の PC で実行します。

## 0. 準備

**端末 A と B の両方**で、リポジトリの最上位ディレクトリから実行します。`NIC` は自分の環境の 10G NIC の名前に変えてください。

```bash
export NIC=enp1s0
export KR260_IP=10.3.0.240
export NIC_MAC=$(cat /sys/class/net/$NIC/address)
echo "$NIC $NIC_MAC $KR260_IP"
```

NIC に `10.0.0.0/8` のアドレスがなければ設定します (端末 A)。ほかで `10.0.0.0/8` を使っている PC では、経路の重複に注意してください。

```bash
sudo ip addr add 10.0.0.219/8 dev $NIC
sudo ip link set $NIC up
```

### KR260 なしでスクリプトを試す (任意)

`comm_server/mock_kr260.py` は、`top_kr260` の代わりに制御パケットへ応答する模擬サーバーです。ボードを使う前に、スクリプトと Python の環境を確認できます。

端末 B で模擬サーバーを起動します。

```bash
(cd comm_server && python3 mock_kr260.py)
```

端末 A で、模擬サーバーに対してメモリのテストを実行します。

```bash
(cd comm_server && python3 test_memory.py --ipaddr 127.0.0.1 --macaddr $NIC_MAC)
```

正常: 8 行すべて `OK` で、最後に `PASSED` と出て、端末 B に `kick: 8 frames` と出る。模擬サーバーは MFF フレームを送らないので、tcpdump には何も出ません。

エラーを検出できることを確認するには、Ctrl+C で止めてから次のように起動し、同じテストをもう一度実行します。アドレス 3 が `NG` になり、`FAILED` と出ます。

```bash
(cd comm_server && python3 mock_kr260.py --bad-addr 3)
```

終わったら Ctrl+C で模擬サーバーを止めます。

## 1. ビルド (端末 A)

UDP IP のネットリストは git に含まれないので、`kr260/lib/` に置いてから確認します。`OK` と出れば正常です。

```bash
(cd kr260/lib && md5sum -c *.md5)
```

シミュレーションのテストを実行します (任意。`iverilog` と `ghdl` が必要)。`all testbenches passed` と出れば正常です。

```bash
(cd kr260 && make test)
```

2 つの設計をビルドします。git のコミット番号が bit に入るので、変更をコミットしてからビルドしてください。

```bash
(cd kr260 && make && make eval_latency)
```

タイミングを確認します。WNS と WHS がどちらも 0 以上なら正常です。

```bash
grep -m1 -A2 "WNS(ns)" kr260/prj/top_kr260.runs/impl_1/*_timing_summary_routed.rpt
grep -m1 -A2 "WNS(ns)" kr260/prj_eval_latency/prj_eval_latency.runs/impl_1/*_timing_summary_routed.rpt
```

bit の先頭には、build ID が `UserID` として入っています。先頭の 7 桁がコミット番号で、最後の 1 桁は未コミットの変更があると 1 です。

```bash
head -c 200 kr260/prj/top_kr260.runs/impl_1/top_kr260.bit | strings | head -4
```

## 2. `top_kr260` の確認

### 2.1 書き込み (Tcl Console)

1 行目のパスは、自分の環境の `kr260` ディレクトリに変えてください。

```tcl
cd /path/to/measurement_frame/kr260
open_hw_manager
connect_hw_server -allow_non_jtag
open_hw_target
set dev [lindex [get_hw_devices xck26*] 0]
current_hw_device $dev
set_property PROGRAM.FILE prj/top_kr260.runs/impl_1/top_kr260.bit $dev
set_property PROBES.FILE prj/top_kr260.runs/impl_1/top_kr260.ltx $dev
set_property FULL_PROBES.FILE prj/top_kr260.runs/impl_1/top_kr260.ltx $dev
program_hw_devices $dev
refresh_hw_device $dev
```

正常: `USER_LED[0]` が約 15 Hz、`USER_LED[1]` が約 6 Hz で点滅する。

### 2.2 疎通 (端末 A)

```bash
ping -c 4 $KR260_IP
```

正常: 応答がある。

設計と版を確認します。

```bash
(cd comm_server && python3 show_version.py --ipaddr $KR260_IP)
```

正常: design が `top_kr260` で、build ID がビルドに使ったコミットと一致する。

### 2.3 制御と送信

端末 B でキャプチャを始めます。

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 8 ether proto 0x3434
```

端末 A で、8 ワードを書き込み、読み戻して照合し、8 フレームを送ります。

```bash
(cd comm_server && python3 test_memory.py --ipaddr $KR260_IP --macaddr $NIC_MAC)
```

正常:

- 端末 A: 8 行すべて `OK` で、最後に `PASSED` と出る
- 端末 B: 8 フレームを表示して自動で止まる。長さは 64。内容は次のとおり

| 位置 (バイト) | 内容 | 期待値 |
|---|---|---|
| `0x00` | 宛先 MAC | `$NIC_MAC` |
| `0x06` | 送信元 MAC | `001b 1aff ff00` |
| `0x0c` | EtherType, Version | `3434 0002` |
| `0x10` | Step ID | 0〜7 の連番 |
| `0x18` | Device ID, Qubits | 0, `0x40` |
| `0x20` | Info bits | 1 |
| `0x24` | データ | `0001 0001 0001 0001`、`0002 0002 0002 0002`、…、`0008 0008 0008 0008` の順 |
| `0x2c` | 余白 | 0 |

フレームの間隔を確認するときは、同じコマンドに `--debug-tick` を付けます。`0x10` からの 4 バイトが時刻カウンタ (250 MHz) になり、フレームごとに 255 (`0xff`) 増えます。`0x14` からの 4 バイトが Step ID です。

8 バイトの倍数でないペイロード (39 バイト) を確認するときは、`--num-qubits 100 --num-info 3` を付けます。長さは 75 です。

最長のペイロード (1000 バイト) を確認するときは、コマンドを次に変え、tcpdump の `-c 8` を `-c 32` に変えます。長さは 1036 です。

```bash
(cd comm_server && python3 test_memory.py --ipaddr $KR260_IP --macaddr $NIC_MAC --num-qubits 8000 --num 32 | tail -3)
```

メモリの読み書きは、3 秒待っても応答がなければ、最大 3 回まで再送します。`Timeout` と `Retry 1/3` が出ても、最後が `PASSED` なら正常です。

tcpdump で受信したフレームが欠けるときは、VIO の `sender_measure_wait_const` でフレームの間隔を広げます。間隔は (設定値 + 5) x 4 ns で、初期値の `00FA` では約 1.02 us、`0FA0` では約 16 us です。例えば、受信側が 1 GbE のときは、1000 バイトのペイロードを初期値の間隔で続けて受信できません。Tcl Console で次を実行してから、もう一度送ります。

```tcl
set p [get_hw_probes sender_measure_wait_const -of_objects [get_hw_vios]]
set_property OUTPUT_VALUE_RADIX HEX $p
set_property OUTPUT_VALUE 0FA0 $p
commit_hw_vio $p
```

確認が終わったら、`00FA` に戻します。bit を書き込み直しても初期値に戻ります。

## 3. `top_kr260_mff_eval_latency` の確認

### 3.1 書き込み (Tcl Console)

手順 2.1 に続けて実行します。

```tcl
set dev [current_hw_device]
set_property PROGRAM.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.bit $dev
set_property PROBES.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.ltx $dev
set_property FULL_PROBES.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.ltx $dev
program_hw_devices $dev
refresh_hw_device $dev
```

VIO を操作するコマンドを定義します。

```tcl
proc vio {name value} {
    set p [get_hw_probes $name -of_objects [get_hw_vios]]
    set_property OUTPUT_VALUE_RADIX HEX $p
    set_property OUTPUT_VALUE $value $p
    commit_hw_vio $p
}
proc kick {} { vio vio_sender_ctrl 80FA; vio vio_sender_ctrl 00FA }
```

### 3.2 宛先 MAC アドレスの設定 (端末 A)

書き込みのたびに必要です。設定するまで何も送信されません。

```bash
ping -c 4 $KR260_IP
(cd comm_server && python3 -c 'import os; from expr_ctrl import ExprCtrl; ExprCtrl(os.environ["KR260_IP"]).set_mac_address(os.environ["NIC_MAC"])')
```

正常: ping に応答があり、2 行目は何も表示しない。

設計と版を確認します。

```bash
(cd comm_server && python3 show_version.py --ipaddr $KR260_IP)
```

正常: design が `top_kr260_mff_eval_latency` と出る。

### 3.3 単発送信

端末 B:

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 2 ether proto 0x3434
```

Tcl Console (ペイロード 32 バイトと 38 バイトで 1 フレームずつ):

```tcl
vio vio_num_of_bytes 0020
kick
vio vio_num_of_bytes 0026
kick
vio vio_num_of_bytes 0020
```

正常:

| フレーム | 長さ | Step ID (`0x10`) | Qubits (`0x1c`) |
|---|---|---|---|
| 1 個目 | 68 | 0 | `0x100` |
| 2 個目 | 74 | 1 | `0x130` |

時刻カウンタは `0x24` から 8 バイトで、その後ろは 0 です。

### 3.4 連続送信

端末 B:

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 20 ether proto 0x3434
```

Tcl Console で送信を始めます。

```tcl
vio vio_sender_ctrl 7FFF
```

正常: Step ID が連番で、時刻カウンタがフレームごとに 16392 (`0x4008`、約 65.6 us) 増える。

**`-c 20` で止まるのは tcpdump だけで、KR260 は送信を続けます。** Tcl Console で必ず止めます。

```tcl
vio vio_sender_ctrl 00FA
```

止まったことを端末 B で確認します。`0 packets captured` と出れば正常です。

```bash
sudo timeout 3 tcpdump -i $NIC -e -nn ether proto 0x3434
```

`vio_sender_ctrl` の値の意味:

| ビット | 意味 |
|---|---|
| 15 | 0 から 1 にすると 1 フレーム送信 |
| 14 | 1 の間、連続送信 |
| 13:0 | 連続送信の間隔 (`gap_value`)。ペイロード 32 バイトなら周期は `gap_value` + 9 サイクル (1 サイクル = 4 ns) |

### 3.5 往復遅延

PC がフレームを送り返し、ILA が受信時の時刻カウンタと一緒に記録します。フレーム内の時刻カウンタとの差が往復遅延です。PC の処理時間も含みます。

端末 A で、折り返しのプログラムをビルドします。

```bash
cmake -S . -B build && cmake --build build -j --target ethernet_reflector
```

端末 B で起動します。MFF フレームを、MAC アドレスだけ書き換えて送信元に返します。

```bash
sudo ./build/ethernet_reflector -v $NIC
```

ILA で、戻ってくるフレームを待ちます (Tcl Console)。

```tcl
set ila [get_hw_ilas -of_objects [current_hw_device] -filter {CELL_NAME =~ "*ila_ether_snoop_i*"}]
set_property CONTROL.TRIGGER_POSITION 16 $ila
set_property TRIGGER_COMPARE_VALUE eq128'hXXXX3434XXXXXXXXXXXXXXXXXXXXXXXX [get_hw_probes pEther_Snoop_Data -of_objects $ila]
run_hw_ila $ila
```

1 フレーム送り、波形を表示します (Tcl Console)。

```tcl
kick
wait_on_hw_ila -timeout 1 $ila
display_hw_ila_data [upload_hw_ila_data $ila]
```

正常: 端末 B に `length:68` の行が出て、ILA がトリガする。

波形から次の値を読みます。トリガの位置はフレームの 2 ビート目です (フレームの間は `pEther_Snoop_Enable` が 1)。

| 値 | 読む場所 |
|---|---|
| `rx` | 1 ビート目の `tick_counter` |
| `tx` | 3 ビート目の `pEther_Snoop_Data[47:0]` と、4 ビート目の `[127:112]` をつなげた 64 ビット |

`0x0` の部分にそれぞれの値を入れて、遅延を計算します (端末 A)。

```bash
python3 -c 'rx, tx = 0x0, 0x0; print((rx - tx) * 4, "ns")'
```

折り返しは Ctrl+C で止めます。表示の分だけ次のフレームの処理が遅れるので、評価のときは `-v` を外します。

## 困ったとき

| 症状 | 確認すること |
|---|---|
| LED が点滅しない | 書き込みのエラー、SYSCLK |
| ping に応答がない | SFP+ の接続、`ip addr show $NIC`、`ip neigh show $KR260_IP` |
| `Timeout` の後に `UnboundLocalError` が出る | KR260 から応答がない (メモリの読み書きでは、3 回再送しても応答がない)。ping、`$KR260_IP`、PC のファイアウォール |
| 制御は通るがフレームが見えない | tcpdump の `$NIC`、設定した `$NIC_MAC`。遅延評価設計では、書き込み後に 3.2 を実行したか |
| フレームの一部が欠ける | 受信側の速度。2.3 のとおり `sender_measure_wait_const` で間隔を広げる |
| VIO や ILA が見つからない | `.ltx` が `.bit` と同じビルドのものか |
| 3.5 で ILA がトリガしない | 折り返しのプログラムにフレームが表示されるか。表示されるなら、tcpdump でフレームの送信元 MAC が `001b 1aff ff00` か |

パケットの詳細は [KR260 Control Packet Format](../docs/kr260_control_packet_format.md) と [Measurement Frame Format](../docs/measurement_frame_format.md) を参照してください。
