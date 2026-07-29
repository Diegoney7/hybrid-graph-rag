from huggingface_hub import snapshot_download

print("Iniciando descarga...")

path = snapshot_download(
    repo_id="Qwen/Qwen3-VL-4B-Instruct-GGUF",
    allow_patterns="*Q4_K_M.gguf"
)

print("Descargado en:")
print(path)