# typed: false
# frozen_string_literal: true

# SoapySDR plugin that exposes UHD/USRP devices through the SoapySDR API.
# Works with either stock `uhd` or the overclocked `gretel/sdr/uhd-oc` --
# the formula picks whichever is currently installed at parse time. We
# do NOT hardcode any paths to `uhd-oc` here: uhd-oc is meant to be a
# drop-in replacement for `uhd`, and consumers like soapyuhd should not
# need to know which keg is active.
#
# Default `brew install` builds pothosware/SoapyUHD (upstream), pinned
# by SHA for reproducibility. Upstream master is C++17, Boost-free, has
# explicit BUILD_UHD_SUPPORT / BUILD_SOAPY_SUPPORT toggles, and supports
# UHD 4.11.
#
# `brew install --HEAD` builds gretel/SoapyUHD dev, the modernized fork
# (C++20, target-scoped CMake, UHD 4.10 native, post-76f6923 hot-path
# channel-count cache).
#
# This formula is intentionally tap-only by design: the parse-time
# `Formula[...].any_version_installed?` conditional below is not
# acceptable in homebrew-core (which forbids conditional dependencies
# on tap formulae and resolves graphs purely from the .rb at parse
# time without inspecting the local Cellar). A future homebrew-core
# variant would replace the conditional block with a single
# `depends_on "uhd"`.
class Soapyuhd < Formula
  desc "SoapySDR plugin for UHD/USRP devices"
  homepage "https://github.com/pothosware/SoapyUHD"
  license "GPL-3.0-or-later"
  revision 4

  stable do
    # Upstream master tip post-0.4.2, pinned by SHA so the default
    # install is reproducible across upstream pushes.
    url "https://github.com/pothosware/SoapyUHD/archive/fd3df587c84c5ba250741f7633672de17d7e95bf.tar.gz"
    version "0.4.2"
    sha256 "6d9a48817c1bf7e8a56edb5812abba9c4507b7acb5702b821f964723344104df"
  end

  head do
    url "https://github.com/gretel/SoapyUHD.git", branch: "dev"
  end

  depends_on "cmake" => :build
  depends_on "soapysdr"

  # Parse-time conditional: prefer the overclocked uhd-oc keg if the
  # user has it installed, otherwise pick stock uhd. The two formulae
  # `conflicts_with` each other so at most one is ever installed.
  uhd_oc_installed = begin
    Formula["gretel/sdr/uhd-oc"].any_version_installed?
  rescue FormulaUnavailableError, FormulaUnspecifiedError
    false
  end

  if uhd_oc_installed
    depends_on "gretel/sdr/uhd-oc"
  else
    depends_on "uhd"
  end

  def install
    # UHD 4.11.0.0's log_add.hpp includes <uhd/utils/log_add_impl.hpp>,
    # but that header is missing from the installed headers (fixed
    # upstream after v4.11.0.0). Add the declaration locally when the
    # active uhd / uhd-oc keg does not ship it.
    active_uhd = if Formula["gretel/sdr/uhd-oc"].any_version_installed?
      Formula["gretel/sdr/uhd-oc"]
    else
      Formula["uhd"]
    end
    unless File.exist?("#{active_uhd.opt_include}/uhd/utils/log_add_impl.hpp")
      inreplace "SoapyUHDDevice.cpp",
                "#include <uhd/utils/log_add.hpp>",
                "#include <uhd/utils/log.hpp>\n" \
                "#include <functional>\n" \
                "namespace uhd { namespace log {\n" \
                "using log_fn_t = std::function<void(const uhd::log::detail::logging_info&)>;\n" \
                "UHD_API void add_logger(const std::string& key, log_fn_t logger_fn);\n" \
                "} }"
    end

    # No UHD_DIR / UHD_INCLUDE_DIRS / UHD_LIBRARIES override: the
    # active uhd / uhd-oc keg is on CMAKE_PREFIX_PATH automatically
    # via Homebrew's superenv, so `find_package(UHD NO_MODULE)`
    # resolves against `<keg>/lib/cmake/uhd/UHDConfig.cmake` directly.
    # BUILD_SOAPY_SUPPORT=OFF: the soapySupport target (UHD<-Soapy)
    # installs into ${UHD_ROOT}/lib/uhd/modules outside our keg
    # sandbox, writing into the uhd / uhd-oc keg. SoapySDR consumers
    # only need uhdSupport (Soapy<-UHD).
    args = std_cmake_args + %W[
      -DSoapySDR_DIR=#{Formula["soapysdr"].opt_lib}/cmake/SoapySDR
      -DBUILD_SOAPY_SUPPORT=OFF
    ]

    system "cmake", "-S", ".", "-B", "build", *args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def caveats
    <<~EOS
      soapyuhd links against whichever uhd keg was active at build
      time (stock `uhd` or `gretel/sdr/uhd-oc`). The RPATH is baked
      into the uhdSupport plugin and points at that specific keg's
      lib dir.

      After switching between `uhd` and `uhd-oc` you MUST rebuild
      soapyuhd or its plugin will fail to dlopen libuhd:

        brew reinstall gretel/sdr/soapyuhd

      Same applies to any other consumer of libuhd (gnuradio, etc.).

      Default install builds pothosware/SoapyUHD upstream master pinned
      by SHA (post-0.4.2, UHD 4.11 support). To use the gretel fork
      (C++20, Boost-free, post-76f6923 hot-path optimizations):

        brew install --HEAD gretel/sdr/soapyuhd
    EOS
  end

  test do
    output = shell_output("#{Formula["soapysdr"].opt_bin}/SoapySDRUtil --info 2>&1")
    assert_match "uhd", output

    # Probe for UHD devices via the just-installed uhdSupport module.
    # Without USRP hardware attached, SoapySDRUtil exits 1 and prints
    # "No devices found" -- which still proves the module loaded and
    # the driver registered with SoapySDR. With hardware attached,
    # exit 0 + "Found device" appears instead. Mask the exit code via
    # `|| true` so the assertion runs in both cases.
    probe = shell_output("#{Formula["soapysdr"].opt_bin}/SoapySDRUtil --find=driver=uhd 2>&1 || true")
    assert_match(/(No devices found|Found device)/, probe)
  end
end
