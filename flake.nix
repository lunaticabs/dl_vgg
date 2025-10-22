# flake.nix
{
  description = "A fully reproducible development environment for mmpretrain with mmcv-full";

  # 1. 输入 (Inputs)
  #    这里声明了项目的所有外部依赖。
  inputs = {
    # 我们将 nixpkgs 作为一个输入，并将其固定到 nixos-unstable 分支
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # flake-utils 帮助我们轻松地为多个系统（如 Linux, macOS）编写配置
    flake-utils.url = "github:numtide/flake-utils";
  };

  # 2. 输出 (Outputs)
  #    这个函数接收所有输入，并定义了 flake 提供了什么。
  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    # 使用 flake-utils 的 eachDefaultSystem 为常见系统生成配置
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        # 为当前系统导入 nixpkgs
        pkgs = import nixpkgs {
          inherit system;
          # 允许安装一些可能被认为 "unfree" 的包
          config.allowUnfree = true;
        };

        # Python 版本
        python = pkgs.python312;

        # 3. 定义如何构建 mat4py v0.2.0 (因为它不在 nixpkgs 中)
        mat4py = python.pkgs.buildPythonPackage rec {
          pname = "mat4py";
          version = "0.6.0";

          # 从 PyPI 下载源码
          src = pkgs.fetchPypi {
            inherit pname version;
            # 这是 mat4py-0.2.0.tar.gz 的 sha256 哈希
            hash = "sha256-Q4kn5sFoMaM3WW9ZPrCzkcTPbJgigLY1rkEugN/3/Qc=";
          };

          pyproject = true;
          build-system = with python.pkgs; [ setuptools ];

          propagatedBuildInputs = [ ];

          doCheck = false;
        };

        model-index = python.pkgs.buildPythonPackage rec {
          pname = "model-index";
          version = "0.1.11";

          src = pkgs.fetchFromGitHub {
            owner = "paperswithcode";
            repo = "model-index";
            rev = "09c7865ab2cbe00827d3af879a2faf7d286cb1b7";
            hash = "sha256-8WQwgnZcdfbCQm9CjRUKpRfX2Otd9PYMWrDsmArxS4s=";
          };

          pyproject = true;
          build-system = with python.pkgs; [
            setuptools
          ];

          # postPatch = ''
          #   echo 'pyyaml
          #   markdown
          #   ordered-set
          #   click' > requirements.txt
          # '';

          propagatedBuildInputs = with python.pkgs; [
            pyyaml
            ordered-set
            markdown
            click
          ];

          doCheck = false;
        };

        mmcv-full = python.pkgs.buildPythonPackage rec {
          pname = "mmcv-full";
          version = "2.2.0";

          src = pkgs.fetchFromGitHub {
            owner = "open-mmlab";
            repo = "mmcv";
            rev = "v${version}";
            hash = "sha256-NNF9sLJWV1q6uBE73LUW4UWwYm4TBMTBJjJkFArBmsc=";
          };

          pyproject = true;
          build-system = with python.pkgs; [ setuptools ];

          propagatedBuildInputs = with python.pkgs; [
            mmengine
            opencv4
            numpy
            pyyaml
            tqdm
            addict
            yapf
            pillow
            packaging
            pytorch-bin
          ];

          MMCV_WITH_OPS = "1";
          FORCE_CUDA = "0";

          doCheck = false;
        };

        mmpretrain = python.pkgs.buildPythonPackage rec {
          pname = "mmpretrain";
          version = "1.2.0";

          src = pkgs.fetchFromGitHub {
            owner = "open-mmlab";
            repo = "mmpretrain";
            rev = "v${version}";
            hash = "sha256-3aEEtfhK7hpzJ/rM7yb2MNRh7J85RWD05ppgOURQb04=";
          };

          pyproject = true;
          build-system = with python.pkgs; [ setuptools ];

          postPatch = ''
            sed -i 's/modelindex/model-index/g' requirements/runtime.txt
          '';

          propagatedBuildInputs = with python.pkgs; [
            einops
            mat4py
            model-index
            mmcv-full
            mmengine
            numpy
            rich
            matplotlib
            tqdm
            scikit-learn
            scipy
            torchvision-bin
          ];

          doCheck = false;
        };

      in
      {

        devShells.default = pkgs.mkShell {
          name = "mmpretrain-flake-env";

          packages = with pkgs; [
            git
            (python.withPackages (ps: [
              mmpretrain
              ps.ipython
            ]))
          ];

          # 进入 shell 时自动执行的命令
          shellHook = ''
            echo "Welcome to the mmpretrain Flake environment!"
            echo "Using mmcv-full v${mmcv-full.version} and mmpretrain v${mmpretrain.version}"

            ln -sfn ${mmpretrain.src}/configs ./configs
            ln -sfn ${mmpretrain.src}/demo ./demo
            echo "Created symlinks for 'configs' and 'demo' directories."
          '';
        };
      }
    );
}
