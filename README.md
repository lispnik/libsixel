# libsixel

[![Linux](https://github.com/lispnik/libsixel/actions/workflows/ci-linux.yml/badge.svg)](https://github.com/lispnik/libsixel/actions/workflows/ci-linux.yml)
[![macOS](https://github.com/lispnik/libsixel/actions/workflows/ci-macos.yml/badge.svg)](https://github.com/lispnik/libsixel/actions/workflows/ci-macos.yml)
[![Windows](https://github.com/lispnik/libsixel/actions/workflows/ci-windows.yml/badge.svg)](https://github.com/lispnik/libsixel/actions/workflows/ci-windows.yml)

A Common Lisp CFFI binding to [libsixel](https://github.com/saitoha/libsixel),
the SIXEL graphics encoder/decoder. It lets you show images in terminals that
support SIXEL (xterm `-ti vt340`, mlterm, WezTerm, foot, iTerm2, Konsole, …),
and decode SIXEL data back to pixels.

The library has two layers:

- **`libsixel/ffi`** declares every non-deprecated function in `sixel.h`
  one-to-one (`sixel_dither_new` → `ffi:sixel-dither-new`), along with the
  status-code constants.
- **`libsixel`** is the Lisp interface. Failures signal `sixel-error`, enums
  are keywords, pixels are `(unsigned-byte 8)` vectors, and output goes to
  Lisp streams.

## Requirements

- SBCL. The code is mostly portable CFFI, but it is only tested on SBCL.
- libsixel 1.8.x: `brew install libsixel`, `apt install libsixel-dev`, etc.
  Set `LIBSIXEL_LIBRARY=/path/to/libsixel.so` to choose which library is
  loaded.
- [ocicl](https://github.com/ocicl/ocicl) to fetch `cffi` and `fiveam`.

## Usage

```lisp
(asdf:load-system :libsixel)

;; Show an image file in the terminal.
(write-string (libsixel:encode-file-to-string "cat.png" :width 400))

;; Encode raw pixels: a 64x64 RGB gradient.
(let ((px (make-array (* 64 64 3) :element-type '(unsigned-byte 8))))
  (dotimes (y 64)
    (dotimes (x 64)
      (let ((i (* 3 (+ x (* 64 y)))))
        (setf (aref px i) (* 4 x) (aref px (+ i 1)) (* 4 y) (aref px (+ i 2)) 128))))
  (libsixel:encode px 64 64 :colors 64 :diffusion :fs))   ; to *standard-output*

;; Decode SIXEL back to indexed pixels.
(multiple-value-bind (pixels width height palette ncolors)
    (libsixel:decode sixel-string)
  ...)

;; Load any image libsixel can read; animated GIFs give one frame each.
(dolist (frame (libsixel:load-image "anim.gif"))
  (format t "~Dx~D ~S~%" (libsixel:frame-width frame)
          (libsixel:frame-height frame) (libsixel:frame-pixelformat frame)))
```

### Overview

| Area | Functions |
|---|---|
| Encoding pixels | `encode`, `encode-to-string` |
| Output contexts | `make-output`, `with-output`, `free-output` (sinks: a character stream, a binary stream, or a function that receives octet vectors; options include `:8bit`, `:skip-dcs-envelope`, `:palette-type`, `:encode-policy`) |
| Palettes | `make-dither`, `builtin-dither`, `with-dither`, `dither-palette` (setf-able), `set-dither-options` |
| Decoding | `decode` (SIXEL → indexed pixels and an RGB palette), `decode-file` (SIXEL file → PNG) |
| Image files | `load-image`, `write-image` (PNG) |
| Pixel helpers | `scale-image`, `normalize-pixels`, `compute-depth` |
| img2sixel engine | `make-encoder`, `with-encoder`, `encoder-set-option`, `encode-file`, `encode-file-to-string` |
| Errors | `sixel-error`, `sixel-error-status`, `check-status`, `format-error` |

Encoder options are named after img2sixel's long options: `:colors`,
`:width`, `:height`, `:diffusion`, `:quality`, `:builtin-palette`, `:crop`,
`:bgcolor`, `:static`, `:8bit-mode`, and others. Keyword values are passed
the way img2sixel expects them, so `:a-dither` becomes `"a_dither"`.

## Notes and caveats

- **Errors raised in callbacks are caught.** If a Lisp error happens inside
  an output or image-loading callback, the binding stores it, tells libsixel
  the call failed, and signals the same error again once libsixel returns. It
  never unwinds through C frames.
- **Built-in palettes are read-only.** `sixel_dither_get` points the dither
  at libsixel's static tables, so writing its palette would crash. Setting
  `dither-palette` on a built-in dither signals an error instead.
- **`sixel_encoder_encode_bytes` is only in the FFI layer.** Before
  1.8.7-r2 it freed the caller's buffer; from 1.8.7-r2 on it copies it. A
  safe wrapper would have to know which version is loaded.
- **The encoder writes to a file descriptor, not a Lisp stream.** By default
  it writes to fd 1. Pass `:outfile`, or use `encode-file-to-string`, which
  goes through a temporary file. The encoder also reads the `SIXEL_COLORS`
  and `SIXEL_BGCOLOR` environment variables.
- **`scale-image` always returns RGB888.** libsixel's own scaler handles
  formats that aren't RGB888 incorrectly, so the binding converts the input
  first.
- **Homebrew's libsixel is built with debugging enabled** and prints messages
  such as `making histogram...` to stderr. The binding can't suppress them.

## Development

```
ocicl install   # restore dependencies (ocicl/ is gitignored)
make test       # run the FiveAM suite; exits non-zero on failure
make clean      # remove fasls and this tree's ASDF cache
```

From a REPL: `(asdf:test-system :libsixel)`, or
`(fiveam:run! 'libsixel/test::encode-decode-round-trip)` to run one test.

## License

MIT. libsixel itself is MIT-licensed.
