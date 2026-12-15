# typed: false
# frozen_string_literal: true

# libiio v0.x C headers, for consumers that still compile against the v0
# API and link the v1.0 compatibility library (libiio.so.0).
# libiio 1.0 moved and rewrote its headers (include/iio/iio.h) and does
# not install the old top-level iio.h.
class LibiioV0Headers < Formula
  desc "libiio 0.x C headers for v0-API consumers"
  homepage "https://github.com/analogdevicesinc/libiio"
  url "https://github.com/analogdevicesinc/libiio/archive/refs/tags/v0.26.tar.gz"
  sha256 "fb445fb860ef1248759f45d4273a4eff360534480ec87af64c6b8db3b99be7e5"
  license "LGPL-2.1-or-later"
  head "https://github.com/analogdevicesinc/libiio.git", branch: "libiio-v0"

  livecheck do
    skip "pinned to v0.26 by design"
  end

  conflicts_with "pothosware/pothos/libiio",
    because: "both install include/iio.h"

  def install
    # v0.26 keeps the header at the repository root.
    include.install "iio.h"
  end

  test do
    # `iio_create_default_context` exists only in the v0.x API; the v1.0
    # header has iio_create_context instead. Compile-only check, no link.
    (testpath/"test.c").write <<~C
      #include <iio.h>
      __typeof__(iio_create_default_context) *p = &iio_create_default_context;
      int main(void) { (void)p; return 0; }
    C
    system ENV.cc, "-I#{include}", "-fsyntax-only", "test.c"
  end
end
