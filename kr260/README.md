# dummy syndrome generator on KR260

## Environment

- Vivado 2024.2.2

## Build

```
$ ruby create_prj.rb
$ vivado -mode batch -source ./create_prj.tcl
```

To build the project for latency evaluation (`top_kr260_mff_eval_latency`),

```
$ ruby create_prj_eval_latency.rb
$ vivado -mode batch -source ./create_prj_eval_latency.tcl
```

The project is created in `prj_eval_latency`.

Set the destination MAC address by the command `E10003` before sending frames, as for `top_kr260`.
Nothing is sent until it is set. In the `comm_server` directory,

```
$ python3 -c 'from expr_ctrl import ExprCtrl; ExprCtrl("10.3.0.240").set_mac_address("02:00:00:00:00:01")'
```

Then the sender is controlled by VIO. See the comment in `sources/top_kr260_mff_eval_latency.vhd`.
