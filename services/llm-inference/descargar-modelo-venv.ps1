# Script para descargar modelos usando el entorno virtual específico
# -Archivo: descarga SOLO ese archivo/cuantización + config/tokenizer. Ejemplos:
#   -Archivo "Q4_0"         → solo *Q4_0*.gguf (p. ej. gpt-oss-20b-Q4_0.gguf)
#   -Archivo "gpt-oss-20b-Q4_0.gguf"  → solo ese archivo
#   -Archivo "*Q4_K_M*"     → patrón libre
# Si se omite, se descargan todos los archivos del repo.
param(
    [string]$Modelo = "microsoft/Phi-3-mini-4k-instruct",
    [string]$VenvPath = "D:\Clases\Clases_LLM\CodigosPythonLLM\Ollmapython\Scripts\python.exe",
    [string]$Archivo = ""
)

$CacheDir = "$env:USERPROFILE\.cache\huggingface"

# Función para leer token del archivo .env
function Get-HfTokenFromEnv {
    $envFile = Join-Path $PSScriptRoot ".env"
    if (-not (Test-Path $envFile)) {
        # Intentar también en el directorio actual
        $envFile = Join-Path (Get-Location) ".env"
    }
    if (Test-Path $envFile) {
        $content = Get-Content $envFile
        foreach ($line in $content) {
            # Ignorar comentarios y líneas vacías
            $line = $line.Trim()
            if ($line -match '^#|^$') { continue }
            
            # Buscar HF_TOKEN con o sin espacios alrededor del =
            if ($line -match '^\s*HF_TOKEN\s*=\s*(.+)$') {
                $token = $matches[1].Trim()
                # Limpiar comillas si existen
                $token = $token -replace '^["'']|["'']$', ''
                if ($token) {
                    return $token
                }
            }
        }
    }
    return $null
}

# Construir allow_patterns si se especificó -Archivo (solo una cuantización/archivo)
$allowPatternsJson = $null
if ($Archivo.Trim() -ne "") {
    $base = @("config.json", "tokenizer.json", "tokenizer_config.json", "special_tokens_map.json", "*.model")
    $wp = $Archivo.Trim()
    if ($wp -match '\*') { }
    elseif ($wp -match '\.(gguf|safetensors|bin)$') { }
    else { $wp = "*$wp*.gguf" }
    $allowPatternsJson = ($base + $wp) | ConvertTo-Json -Compress
    Write-Host "Filtro: solo config/tokenizer y: $wp" -ForegroundColor Magenta
}

# Obtener token de .env o variable de entorno
$hfToken = Get-HfTokenFromEnv
if (-not $hfToken) {
    $hfToken = $env:HF_TOKEN
}

# Configurar token en variable de entorno para el script Python
if ($hfToken) {
    $env:HF_TOKEN = $hfToken
    Write-Host "`n=== Descarga de Modelo (usando entorno virtual) ===" -ForegroundColor Cyan
    Write-Host "Modelo: $Modelo" -ForegroundColor Yellow
    Write-Host "Entorno virtual: $VenvPath" -ForegroundColor Gray
    Write-Host "Cache: $CacheDir" -ForegroundColor Gray
    Write-Host "Token HF: Configurado (${hfToken.Substring(0, [Math]::Min(10, $hfToken.Length))}...)" -ForegroundColor Gray
    Write-Host ""
} else {
    Write-Host "`n=== Descarga de Modelo (usando entorno virtual) ===" -ForegroundColor Cyan
    Write-Host "Modelo: $Modelo" -ForegroundColor Yellow
    Write-Host "Entorno virtual: $VenvPath" -ForegroundColor Gray
    Write-Host "Cache: $CacheDir" -ForegroundColor Gray
    Write-Host "[ADVERTENCIA] No se encontro HF_TOKEN en .env ni en variables de entorno" -ForegroundColor Yellow
    Write-Host "Si el modelo requiere acceso, necesitaras configurar HF_TOKEN`n" -ForegroundColor Yellow
}

# Verificar que el entorno virtual existe
if (-not (Test-Path $VenvPath)) {
    Write-Host "[ERROR] Entorno virtual no encontrado en: $VenvPath" -ForegroundColor Red
    Write-Host "Verifica la ruta o crea el entorno virtual primero.`n" -ForegroundColor Yellow
    exit 1
}

Write-Host "[OK] Entorno virtual encontrado`n" -ForegroundColor Green

# Verificar Python del venv
$pythonVersion = & $VenvPath --version 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] El entorno virtual no tiene Python funcional" -ForegroundColor Red
    exit 1
}
Write-Host "[OK] Python del venv: $pythonVersion`n" -ForegroundColor Green

# Verificar/instalar huggingface_hub
Write-Host "Verificando huggingface_hub en el entorno virtual..." -ForegroundColor Yellow
$hfHubCheck = & $VenvPath -c "import huggingface_hub; print('OK')" 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "Instalando huggingface_hub en el entorno virtual..." -ForegroundColor Yellow
    & $VenvPath -m pip install huggingface_hub
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] No se pudo instalar huggingface_hub" -ForegroundColor Red
        exit 1
    }
    Write-Host "[OK] huggingface_hub instalado`n" -ForegroundColor Green
} else {
    Write-Host "[OK] huggingface_hub disponible`n" -ForegroundColor Green
}

# Verificar/instalar hf_xet para mejor rendimiento con Xet Storage
Write-Host "Verificando hf_xet para optimizar descargas..." -ForegroundColor Yellow
$hfXetCheck = & $VenvPath -c "import hf_xet; print('OK')" 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "Instalando hf_xet para mejor rendimiento..." -ForegroundColor Yellow
    & $VenvPath -m pip install hf_xet
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ADVERTENCIA] No se pudo instalar hf_xet, continuando sin él" -ForegroundColor Yellow
        Write-Host "Las descargas pueden ser más lentas.`n" -ForegroundColor Yellow
    } else {
        Write-Host "[OK] hf_xet instalado - descargas optimizadas`n" -ForegroundColor Green
    }
} else {
    Write-Host "[OK] hf_xet disponible - descargas optimizadas`n" -ForegroundColor Green
}

# Pasar allow_patterns al script Python (solo un archivo/cuantización)
if ($allowPatternsJson) {
    $env:HF_ALLOW_PATTERNS = $allowPatternsJson
} else {
    Remove-Item env:HF_ALLOW_PATTERNS -ErrorAction SilentlyContinue
}

# Crear script Python para descargar
$pythonScript = @"
import os
import sys
import time
import json
from huggingface_hub import snapshot_download, login
from pathlib import Path
from huggingface_hub.utils import HfHubHTTPError

# Configurar timeouts más largos para descargas grandes
os.environ['HF_HUB_DOWNLOAD_TIMEOUT'] = '600'  # 10 minutos por archivo
os.environ['HF_HUB_DOWNLOAD_RETRIES'] = '10'  # 10 reintentos

# Patrones: si HF_ALLOW_PATTERNS está definido, solo se descargan esos archivos (p. ej. una cuantización)
allow_patterns = json.loads(os.environ['HF_ALLOW_PATTERNS']) if os.environ.get('HF_ALLOW_PATTERNS') else None

# Obtener token si existe
token = os.getenv('HF_TOKEN')
if token:
    try:
        login(token=token, add_to_git_credential=False)
        print('[OK] Autenticado con Hugging Face')
    except Exception as e:
        print(f'[ADVERTENCIA] Error al autenticar: {e}')
        print('[ADVERTENCIA] Continuando sin autenticación...')
else:
    print('[ADVERTENCIA] No se encontró HF_TOKEN. Si el modelo requiere acceso, configura el token.')

model_path = '$Modelo'
cache_dir = r'$CacheDir'

# Crear directorio si no existe
Path(cache_dir).mkdir(parents=True, exist_ok=True)

print(f'Descargando: {model_path}')
print(f'Directorio de cache: {cache_dir}')
print('Esto puede tardar varios minutos...')
if allow_patterns:
    print('Descargando SOLO: config, tokenizer y el archivo/cuantizacion indicado (no todos los GGUF).')
else:
    print('Descargando TODOS los archivos incluyendo safetensors...')
print('Timeouts configurados: 10 minutos por archivo, 10 reintentos')
print('')

max_retries = 5
retry_count = 0
success = False

while retry_count < max_retries and not success:
    try:
        if retry_count > 0:
            print(f'Reintento {retry_count}/{max_retries}...')
            time.sleep(5)  # Esperar 5 segundos antes de reintentar
        
        # Descargar: todo el repo o solo allow_patterns (p. ej. una cuantización)
        snapshot_download(
            repo_id=model_path,
            cache_dir=cache_dir,
            local_files_only=False,
            allow_patterns=allow_patterns  # None = todo; si hay lista = solo esos archivos
        )
        success = True
        print('')
        print('[OK] Descarga completada exitosamente!')
        print(f'Modelo guardado en: {cache_dir}')
        
        # Verificar que los safetensors esten presentes
        model_dir = Path(cache_dir) / 'hub' / f'models--{model_path.replace("/", "--")}'
        if model_dir.exists():
            print(f'Ubicacion del modelo: {model_dir}')
            snapshots = list(model_dir.glob('snapshots/*'))
            if snapshots:
                snapshot_path = snapshots[0]
                print(f'Snapshot: {snapshot_path.name}')
                
                # Verificar archivos de pesos (safetensors o gguf)
                safetensors = list(snapshot_path.glob('*.safetensors'))
                gguf = list(snapshot_path.glob('*.gguf'))
                pesos = safetensors or gguf
                if pesos:
                    total_size = sum(f.stat().st_size for f in pesos)
                    ext = 'safetensors' if safetensors else 'gguf'
                    print(f'[OK] Archivos {ext} encontrados: {len(pesos)}')
                    print(f'[OK] Tamaño total: {total_size / (1024**3):.2f} GB')
                    for f in pesos:
                        print(f'  - {f.name}: {f.stat().st_size / (1024**2):.2f} MB')
                else:
                    print('[ADVERTENCIA] No se encontraron archivos .safetensors ni .gguf')
                    print('La descarga puede estar incompleta.')
                    
                # Verificar otros archivos importantes
                config = snapshot_path / 'config.json'
                tokenizer = snapshot_path / 'tokenizer.json'
                if config.exists():
                    print('[OK] config.json encontrado')
                if tokenizer.exists():
                    print('[OK] tokenizer.json encontrado')
        else:
            print('[ADVERTENCIA] No se encontro el directorio del modelo')
        
    except (HfHubHTTPError, ConnectionError, TimeoutError) as e:
        retry_count += 1
        error_str = str(e)
        print(f'[ERROR] Error de conexión/timeout (intento {retry_count}/{max_retries}): {error_str}')
        if retry_count >= max_retries:
            print('')
            print('[ERROR] Se agotaron los reintentos. La descarga se reanudará automáticamente')
            print('la próxima vez que ejecutes el script (los archivos parciales se conservan).')
            print('')
            print('Sugerencias:')
            print('1. Verifica tu conexión a internet')
            print('2. Intenta ejecutar el script nuevamente (reanudará desde donde se quedó)')
            print('3. Si el problema persiste, considera usar una conexión más estable')
            sys.exit(1)
        else:
            wait_time = min(30 * retry_count, 120)  # Esperar hasta 2 minutos
            print(f'Esperando {wait_time} segundos antes del siguiente intento...')
            time.sleep(wait_time)
    
    except Exception as e:
        print(f'[ERROR] {e}')
        error_str = str(e)
        if '401' in error_str or 'GatedRepoError' in str(type(e).__name__) or 'restricted' in error_str.lower():
            print('')
            print('Este modelo requiere acceso aprobado y autenticación.')
            print(f'1. Ve a https://huggingface.co/{model_path} para solicitar acceso.')
            print('2. Una vez aprobado, asegúrate de tener HF_TOKEN configurado en el archivo .env')
            print('   o como variable de entorno del sistema.')
            print('3. El token debe tener acceso al modelo solicitado.')
        elif 'token' in error_str.lower() or 'authenticated' in error_str.lower():
            print('')
            print('[ERROR] Problema de autenticación.')
            print('Verifica que HF_TOKEN esté configurado correctamente en el archivo .env')
            print('o como variable de entorno del sistema.')
        sys.exit(1)

if not success:
    print('')
    print('[ERROR] No se pudo completar la descarga después de {max_retries} intentos.')
    print('Los archivos parciales se conservan. Ejecuta el script nuevamente para reanudar.')
    sys.exit(1)
"@

$tempFile = Join-Path $env:TEMP "download_model_venv.py"
$pythonScript | Out-File -FilePath $tempFile -Encoding utf8

Write-Host "Iniciando descarga usando el entorno virtual...`n" -ForegroundColor Yellow

# Ejecutar Python del entorno virtual
& $VenvPath $tempFile

$exitCode = $LASTEXITCODE

# Limpiar
Remove-Item $tempFile -ErrorAction SilentlyContinue

if ($exitCode -eq 0) {
    Write-Host "`n[OK] Descarga completada!" -ForegroundColor Green
    Write-Host "El modelo esta en la ubicacion correcta para que Docker/sglang lo use.`n" -ForegroundColor Green
    
    # Verificar estructura
    $modelPath = Join-Path (Join-Path $CacheDir "hub") "models--$($Modelo.Replace('/', '--'))"
    if (Test-Path $modelPath) {
        Write-Host "Verificando estructura del modelo..." -ForegroundColor Cyan
        $snapshots = Get-ChildItem $modelPath -Directory -Filter "snapshots" -ErrorAction SilentlyContinue
        if ($snapshots) {
            Write-Host "[OK] Estructura correcta - sglang podra usar este modelo`n" -ForegroundColor Green
        }
    }
} else {
    Write-Host "`n[ERROR] Error en la descarga`n" -ForegroundColor Red
}

