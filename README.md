# lumen-compositor

lumen-compositor: picom with Lumen's changes (dust, curtain, damage).

Part of [Lumen](https://github.com/lumen-session/lumen-session). Split out of `madkoding/lumen-wm`, with its history.

## Build

```sh
meson setup build --prefix=$PREFIX && meson install -C build
```

## Test

At run time and in its tests it uses: [lumen-wm](https://github.com/lumen-session/lumen-wm), [lumen-themes](https://github.com/lumen-session/lumen-themes). From a checkout of
[lumen-session](https://github.com/lumen-session/lumen-session), with this repository in `components/lumen-compositor`:

```sh
./fetch.sh && ./build.sh $PREFIX lumen-compositor && ./test.sh $PREFIX lumen-compositor
```

[LUMEN.md](LUMEN.md) says what changed over picom 12.5.
