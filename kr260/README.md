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

The project is created in `prj_eval_latency`. Set `DESTINATION_ADDR` in
`sources/top_kr260_mff_eval_latency.vhd` to the MAC address of the receiver before the build.
The default value is broadcast.
