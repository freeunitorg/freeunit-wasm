# Some common Makefile stuff

# Look for wasi-sysroot in some common places, falling back
# to provided WASI_SYSROOT
ifneq ("$(wildcard /usr/wasm32-wasi)", "")
        # Fedora
        WASI_SYSROOT ?= /usr/wasm32-wasi
else ifneq ("$(wildcard /usr/local/share/wasi-sysroot)", "")
        # FreeBSD
        WASI_SYSROOT ?= /usr/local/share/wasi-sysroot
else ifneq ("$(wildcard /usr/share/wasi-sysroot)", "")
        # Alpine
        WASI_SYSROOT ?= /usr/share/wasi-sysroot
endif

# clang looks for headers and libraries in <sysroot>/{include,lib}/<target>.
# wasi-sdk sysroots (27 here) and Alpine have wasm32-wasip1 directories.  Older
# sysroots, such as Fedora's /usr/wasm32-wasi, have only wasm32-wasi ones:
# build for wasm32-wasi there, and keep clang's deprecation warning for
# that name from failing an E=1 build.
ifneq ("$(wildcard $(or $(WASI_SYSROOT),/usr)/include/wasm32-wasip1)", "")
        WASI_TARGET ?= wasm32-wasip1
else ifneq ("$(wildcard $(or $(WASI_SYSROOT),/usr)/include/wasm32-wasi)", "")
        WASI_TARGET ?= wasm32-wasi
        WASI_INCLUDE = $(or $(WASI_SYSROOT),/usr)/include/wasm32-wasi
        CFLAGS += -Wno-error=deprecated
else
        WASI_TARGET ?= wasm32-wasip1
endif

# bindgen (src/rust/unit-wasm-sys) parses unit-wasm.h with libclang for
# the cargo target, which is always wasm32-wasip1.  Without the sysroot
# it takes <stdint.h> and friends from the host's /usr/include, and with
# a wasm32-wasi only sysroot it needs that include directory named.
ifneq ("$(WASI_SYSROOT)", "")
        export BINDGEN_EXTRA_CLANG_ARGS ?= --sysroot=$(WASI_SYSROOT) \
                $(if $(WASI_INCLUDE),-isystem $(WASI_INCLUDE))
endif

# By default compiler etc output is hidden, use
#   make V=1 ...
# to show it
v = @
ifeq ($V,1)
        v =
endif

# Optionally enable debugging builds with
#   make D=1 ...
# -g is always used, this just changes the optimisation level.
# On GCC this would be -Og, however according to the clang-16(1)
# man page, -O0 'generates the most debuggable code'.
ifeq ($D,1)
        CFLAGS += -O0
else
        CFLAGS += -O2
endif

# Optionally enable Werror with
#   make E=1 ...
ifeq ($E,1)
        CFLAGS += -Werror
endif

# Pretty print compiler etc actions...
PP_CC		= @echo '  CC    '
PP_AR		= @echo '  AR    '
PP_CCLNK	= @echo '  CCLNK '
PP_GEN		= @echo '  GEN   '

CC       = clang
CFLAGS  += -Wall -Wextra -Wdeclaration-after-statement -Wvla \
           -Wmissing-prototypes -Wstrict-prototypes -Wold-style-definition \
           -Wimplicit-function-declaration -Wimplicit-int -Wint-conversion \
           -std=gnu11 -g -fno-common -fno-strict-aliasing \
           --target=$(WASI_TARGET) --sysroot=$(WASI_SYSROOT)
LDFLAGS  = -Wl,--no-entry,--export=__heap_base,--export=__data_end,--export=malloc,--export=free,--stack-first,-z,stack-size=$$((8*1024*1024)) \
           -mexec-model=reactor --rtlib=compiler-rt
