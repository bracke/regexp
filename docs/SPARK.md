# SPARK and GNATprove

Regexp is intended to be SPARK-checkable as a small bounded regular-expression
engine. The public specification and implementation use `SPARK_Mode => On`;
matching and compilation are bounded by public defaults so editor/project-search
callers can avoid unbounded work.

The release proof command is:

```sh
mkdir -p obj/gnatprove-cache
alr exec -- gnatprove -P regexp.gpr --level=4 -j2 --memlimit=1024 \
  --prover=z3,cvc5,altergo \
  --memcached-server=file:"$PWD/obj/gnatprove-cache"
```

This command is mandatory for release validation. The aggregate release checker
`tools/bin/check_all` must fail when Alire GNAT 15 cannot run GNATprove rather
than silently skipping proof or using a system GNATprove.

Run the commands from the repository root. The release checker creates the
cache directory automatically, uses two workers and tries Z3 first.
The 1024 MB limit applies to each prover. GNATprove and its other processes
use additional memory. Use `-j1` for the manual command when RAM is tight.
The file cache lets later runs reuse proof results without a separate server.
For a run without this cache, omit the `--memcached-server` option.

On Linux, if GNATprove reports a stack overflow at the `Range_Data` table in
`regexp_unicode_properties.adb`, retry with a larger stack in a subshell.

```sh
(ulimit -s 131072 && tools/bin/check_all)
```

Current SPARK-enabled units:

- `Regexp` specification
- `Regexp` body
- `Ada_Regexp` compatibility package

When new APIs are added, keep proof scope explicit: prefer bounded data
structures, total status-returning operations, and deterministic failure
statuses over exceptions for ordinary user input.
