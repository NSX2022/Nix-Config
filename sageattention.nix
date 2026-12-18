# SageAttention 2.2.0, built against whatever python3 / torch / CUDA the
# comfyui package is using (it is instantiated via `ps.callPackage`).
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  setuptools,
  wheel,
  ninja,
  torch,
  triton,
  cudaPackages,
  symlinkJoin,
}:

let
  # torch's cpp_extension (used by setup.py) wants a CUDA_HOME with
  # bin/nvcc, include/ and lib64/ in one place. Nix splits these across
  # several outputs, so join them.
  cudaHome = symlinkJoin {
    name = "sageattention-cuda-home";
    paths = with cudaPackages; [
      (lib.getBin cuda_nvcc)
      (lib.getDev cuda_nvcc)
      (lib.getInclude cuda_cudart)
      (lib.getDev cuda_cudart)
      (lib.getLib cuda_cudart)
      (lib.getDev cuda_cccl)
      (lib.getDev libcublas)
      (lib.getLib libcublas)
      (lib.getDev libcusparse)
      (lib.getLib libcusparse)
      (lib.getDev libcusolver)
      (lib.getLib libcusolver)
      (lib.getDev libcurand)
      (lib.getLib libcurand)
    ];
  };
in
(buildPythonPackage.override { stdenv = cudaPackages.backendStdenv; }) rec {
  pname = "sageattention";
  version = "2.2.0";
  pyproject = true;
  pypaBuildFlags = [ "--skip-dependency-check" ];


  src = fetchFromGitHub {
    owner = "thu-ml";
    repo = "SageAttention";
    tag = "v${version}"; # tag verified to exist (commit eb615cf)
    hash = "sha256-luHu7BkOLRg1LfwNvj3ieeaRSYHNYciMK56MCzkUQd4="; # TODO: update manually
  };

  build-system = [
    setuptools
    wheel
    torch # setup.py imports torch at build time
  ];

  nativeBuildInputs = [
    ninja
    cudaPackages.cuda_nvcc
  ];

  buildInputs = with cudaPackages; [
    cuda_cudart
    cccl #formerly cuda_cccl
    libcublas
    libcusparse
    libcusolver
    libcurand
  ];

  dependencies = [
    torch
    triton
  ];

  env = {
    CUDA_HOME = "${cudaHome}";
    # setup.py (v2.2.0) reads this, so no GPU is needed in the sandbox.
    # 12.0 = RTX 50-series (Blackwell). Change if your GPU differs.
    TORCH_CUDA_ARCH_LIST = "12.0";
    MAX_JOBS = "6";
  };

  doCheck = false;
  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail '-std=c++17' '-std=c++20'
  '';
  pythonImportsCheck = [ ]; # importing needs a GPU, which the sandbox lacks

  meta = {
    description = "Quantized attention kernels for faster inference";
    homepage = "https://github.com/thu-ml/SageAttention";
    license = lib.licenses.asl20;
  };
}