{
  config,
  lib,
  pkgs,
  ...
}:
let
  #ollama shaderc fetch (nixpkgs#606755)
  shadercDeps = pkgs.runCommand "llama-cpp-shaderc-deps" { } ''
    mkdir -p $out/third_party
    cp -r ${pkgs.shaderc.src}/* $out/
    chmod -R +w $out
    ln -s ${pkgs.glslang.src} $out/third_party/glslang
    ln -s ${pkgs.spirv-tools.src} $out/third_party/spirv-tools
    ln -s ${pkgs.spirv-headers.src} $out/third_party/spirv-headers
  '';
  ollama-vulkan = pkgs.ollama-vulkan.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.python3 ];
    preBuild =
      lib.replaceStrings
        [
          "cmake -B build \\"
        ]
        [
          "cmake -B build -DGGML_VULKAN_SHADERC_SOURCE_DIR=${shadercDeps} \\"
        ]
        old.preBuild;
  });
in
{
  options.my.ollama.enable = lib.mkEnableOption "Ollama with the Vulkan backend." // {
    default = true;
  };

  config = lib.mkIf config.my.ollama.enable {
    environment.systemPackages = [ ollama-vulkan ];
  };
}
