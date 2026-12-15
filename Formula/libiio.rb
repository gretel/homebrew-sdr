# typed: false
# frozen_string_literal: true

# Library for interfacing with Linux Industrial I/O (IIO) subsystem devices.
# Used by SoapySDR Pluto plugin and gr-iio for talking to ADALM-PLUTO,
# AD9361 dev kits, and other IIO-capable hardware.
class Libiio < Formula
  desc "Library for interfacing with IIO devices"
  homepage "https://github.com/analogdevicesinc/libiio"
  url "https://github.com/analogdevicesinc/libiio/archive/refs/tags/v1.0.0.tar.gz"
  sha256 "b4289bf9971f4a193c8c5f7fb40fbd4bd3f33654936b960b9539c7f2b484e44a"
  license "LGPL-2.1-or-later"
  head "https://github.com/analogdevicesinc/libiio.git", branch: "main"

  livecheck do
    url :stable
    strategy :github_latest
    # Match any vX.Y.Z tag. v1.x breaks the v0.x API/ABI; the compat shim
    # keeps v0 consumers running, but any bump needs a consumer review.
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  depends_on "cmake" => :build
  depends_on "pkgconf" => :build
  depends_on "libusb"
  depends_on "zstd"

  uses_from_macos "libxml2"

  # Pothos tap ships an identically-named formula. Both install
  # `lib/libiio.dylib`, `include/iio.h`, `lib/pkgconfig/libiio.pc` --
  # `brew link` would refuse on file collision. Declare explicitly so
  # the user gets a clear error instead of a cryptic link failure.
  conflicts_with "pothosware/pothos/libiio",
    because: "both install libiio headers and libraries"

  def install
    args = %w[
      -DOSX_FRAMEWORK=OFF
      -DOSX_PACKAGE=OFF
      -DWITH_DOC=OFF
      -DWITH_TESTS=OFF
      -DWITH_EXAMPLES=OFF
      -DPYTHON_BINDINGS=OFF
      -DWITH_NETWORK_BACKEND=ON
      -DWITH_USB_BACKEND=ON
      -DWITH_XML_BACKEND=ON
      -DLIBIIO_COMPAT=ON
      -DWITH_IIOD_V0_COMPAT=ON
    ]

    # utils/ (and examples/) hardcode @executable_path/../.. on macOS, which
    # assumes a framework layout. For a plain install the libraries live in
    # ../lib, so the tools otherwise fail to load libiio.1.dylib.
    inreplace "utils/CMakeLists.txt", '@executable_path/../..', '@executable_path/../lib'
    inreplace "examples/CMakeLists.txt", '@executable_path/../..', '@executable_path/../lib'

    # Two upstream macOS bugs in the v1.0.0 compat shim:
    #  - LIBIIO1_NAME is hardcoded to an iio.framework path even with
    #    OSX_FRAMEWORK=OFF, so the compat library cannot dlopen libiio.1.
    #  - the atexit(compat_lib_exit) hook calls into the compat library
    #    after a consumer has dlclosed it (SoapySDR unloads its modules at
    #    exit), which crashes; a destructor runs at unload instead.
    inreplace "CMakeLists.txt",
              '"iio.framework/Versions/${PROJECT_VERSION}/iio"',
              '"${CMAKE_INSTALL_PREFIX}/lib/libiio.${PROJECT_VERSION_MAJOR}.dylib"'
    inreplace "compat.c",
              "static void compat_lib_exit(void)",
              "static void __attribute__((destructor)) compat_lib_exit(void)"
    inreplace "compat.c",
              "\tiio_dlclose(compat_lib_ptr->lib);",
              "\tif (!compat_lib_ptr) return;\n\tiio_dlclose(compat_lib_ptr->lib);"
    inreplace "compat.c",
              "\tatexit(compat_lib_exit);",
              "\t/* destructor attribute runs at unload; no atexit hook */"

    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"

    # Framework compat shim for the Rust libiio-sys crate (v0.25 ABI).
    # Its build.rs hardcodes -framework iio on macOS (not pkg-config), so
    # the shim must resolve to the v0.x compat library, not libiio.1.
    (frameworks/"iio.framework").mkpath
    ln_sf lib/"libiio.so.0", frameworks/"iio.framework/iio"
  end

  test do
    # Compile and link a tiny C program against the v1.0 API. With no IIO
    # hardware attached, the version getters are still callable on a NULL
    # context.
    (testpath/"test.c").write <<~C
      #include <iio/iio.h>
      #include <stdio.h>
      int main(void) {
          unsigned int major = iio_context_get_version_major(NULL);
          unsigned int minor = iio_context_get_version_minor(NULL);
          printf("libiio %u.%u\\n", major, minor);
          return 0;
      }
    C

    system ENV.cc, "test.c",
                   "-I#{include}",
                   "-L#{lib}", "-liio",
                   "-o", "test"
    output = shell_output("./test")
    assert_match "libiio 1.", output
  end
end
