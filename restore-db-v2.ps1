#requires -version 7
Clear-Host

# ==============================
# CONFIG
# ==============================

$Container  = $null
$DefaultDb  = $null
$UserName   = "sa"
$Password   = "StrongPassword!"
$SqlCmd     = "/opt/mssql-tools18/bin/sqlcmd"

# ==============================
# Test Function
# ==============================

function Test-SqlLogin {

    $result = docker exec -i $Container $SqlCmd `
    -S localhost -U $UserName -P $Password -C `
    -Q "SET NOCOUNT ON; SELECT 1" 2>&1

    if ($result -match "1") {
        Write-Host "Giriş başarılı!" -ForegroundColor Green
        break
    }
    else {
        Write-Host "Giriş başarısız!" -ForegroundColor Red
    }

}

# ==============================
# CONTAINER SELECTION
# ==============================

function Select-MssqlContainer {

    Write-Host ""
    Write-Host "🔎 MSSQL containerlar aranıyor..." -ForegroundColor Cyan

    $raw = docker ps -a --format '{"name":"{{.Names}}","image":"{{.Image}}","state":"{{.State}}"}'

    if (-not $raw) {
        Write-Host "❌ Hiç container bulunamadı." -ForegroundColor Red
        return $null
    }

    $containers = $raw | ForEach-Object { $_ | ConvertFrom-Json }
    $mssqlContainers = $containers | Where-Object { $_.image -match "mssql" }

    if (-not $mssqlContainers) {
        Write-Host "❌ MSSQL container bulunamadı." -ForegroundColor Red
        return $null
    }

    Write-Host ""
    Write-Host "Bulunan MSSQL containerlar:"
    Write-Host "--------------------------------"

    for ($i = 0; $i -lt $mssqlContainers.Count; $i++) {
        $c = $mssqlContainers[$i]
        $color = if ($c.state -eq "running") { "Green" } else { "Yellow" }
        Write-Host "$($i+1)) $($c.name)  |  Image: $($c.image)  |  State: $($c.state)" -ForegroundColor $color
    }

    Write-Host ""
    $choice = Read-Host "Container seç (1-$($mssqlContainers.Count))"

    if ($choice -notmatch '^\d+$' -or
        [int]$choice -lt 1 -or
        [int]$choice -gt $mssqlContainers.Count) {

        Write-Host "❌ Geçersiz seçim." -ForegroundColor Red
        return $null
    }

    return $mssqlContainers[$choice-1].name
}

# ==============================
# Ask Credentials (Optional)
# ==============================

function Ask-Credentials {

    while ($true) {

        Write-Host ""
        Write-Host "🔐 MSSQL Login Bilgileri" -ForegroundColor Cyan
        Write-Host "(Boş geçersen default: $UserName / $Password kullanılacak)"
        Write-Host ""

        $inputUser = Read-Host "Username"
        $inputPass = Read-Host "Password"

        $tempUser = $UserName
        $tempPass = $Password

        if (-not [string]::IsNullOrWhiteSpace($inputUser)) {
            $tempUser = $inputUser
        }

        if ($inputPass.Length -gt 0) {
            $tempPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
                [Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputPass)
            )
        }

        # geçici değerleri test için ata
        $UserName = $tempUser
        $Password = $tempPass

        Write-Host ""
        Write-Host "🔎 Bağlantı test ediliyor..."

        if (Test-SqlLogin) {
            Write-Host "✅ Login başarılı." -ForegroundColor Green
            break
        }
        else {
            Write-Host "❌ Login başarısız! Tekrar deneyin." -ForegroundColor Red
        }
    }
}


# ==============================
# ENSURE CONTAINER
# ==============================

function EnsureContainer {
    $running = docker ps --filter "name=$Container" --format "{{.Names}}"
    if (-not $running) {
        Write-Host "⚠️ Container çalışmıyor. Başlatılıyor..." -ForegroundColor Yellow
        docker start $Container | Out-Null
        Start-Sleep -Seconds 5
    }
}

# ==============================
# SQL EXEC
# ==============================

function RunSql($query) {
    docker exec -i $Container $SqlCmd `
        -S localhost -U $UserName -P $Password -C `
        -W -h -1 -s "|" `
        -Q "SET NOCOUNT ON; $query"
}

# ==============================
# DATABASE LIST RETURN ARRAY
# ==============================

function Get-DatabaseList {

    $result = RunSql "SELECT name FROM sys.databases WHERE database_id > 4"

    $list = @()

    foreach ($line in $result) {
        $name = $line.Trim()
        if (-not [string]::IsNullOrWhiteSpace($name)) {
            $list += $name
        }
    }

    return ,$list   # <-- kritik fix
}

# ==============================
# LOGICAL NAME FETCH (RESTORE)
# ==============================

function Get-LogicalNames($backupPath) {

    $result = docker exec -i $Container $SqlCmd `
        -S localhost -U $UserName -P $Password -C `
        -Q "RESTORE FILELISTONLY FROM DISK = N'$backupPath'" `
        -s "|" -W -h -1

    $dataLogical = $null
    $logLogical  = $null

    foreach ($line in $result) {
        $cols = $line.Split("|")
        if ($cols.Length -gt 2) {
            if ($cols[2] -eq "D") { $dataLogical = $cols[0] }
            if ($cols[2] -eq "L") { $logLogical  = $cols[0] }
        }
    }

    return @($dataLogical, $logLogical)
}

# ============================== ============================== #
#                             MAINNN                            #
# ============================== ============================== #

# ==============================
# INITIAL CONTAINER SELECT
# ==============================

$Container = Select-MssqlContainer

if (-not $Container) {
    Write-Host "Container seçilemedi. Script sonlandırılıyor." -ForegroundColor Red
    exit
}

Write-Host "✅ Seçilen container: $Container" -ForegroundColor Green

Ask-Credentials

# ==============================
# MENU LOOP
# ==============================

while ($true) {

    Write-Host "`n===============================" -ForegroundColor DarkBlue
    Write-Host "     MSSQL Docker CLI Tool     " -ForegroundColor DarkBlue
    Write-Host "===============================" -ForegroundColor DarkBlue
    Write-Host "Aktif Container: $Container" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "1) Restore Database" -ForegroundColor Magenta
    Write-Host "2) Backup Database" -ForegroundColor Magenta
    Write-Host "3) List Databases" -ForegroundColor Magenta
    Write-Host "4) Drop Database" -ForegroundColor Magenta
    Write-Host "5) Container Değiştir" -ForegroundColor Magenta
    Write-Host "6) Exit" -ForegroundColor Magenta
    Write-Host ""

    $choice = Read-Host "Seçim yap"
    Write-Host ""

    switch ($choice) {

        # ==============================
        # RESTORE
        # ==============================
        "1" {
            EnsureContainer

            $bakFiles = Get-ChildItem -Path . -Filter *.bak -ErrorAction SilentlyContinue

            if ($bakFiles.Count -gt 0) {
                Write-Host "Bulunan .bak dosyaları:" -ForegroundColor DarkBlue
                for ($i = 0; $i -lt $bakFiles.Count; $i++) { 
                    Write-Host "$($i+1)) $($bakFiles[$i].Name)" -ForegroundColor White
                }
                Write-Host "$($bakFiles.Count+1)) Custom path" -ForegroundColor White

                $fchoice = Read-Host "Seçim yap"
                Write-Host ""

                if ($fchoice -le $bakFiles.Count) {
                    $File = $bakFiles[$fchoice-1].FullName
                } else {
                    $File = Read-Host "Tam yol gir"
                }
            }
            else {
                $File = Read-Host "Tam yol gir"
            }

            if (-not (Test-Path $File)) {
                Write-Host "❌ Restore edilecek .bak dosyası bulunamadı!" -ForegroundColor Red
                break
            }

            $DefaultDb = [System.IO.Path]::GetFileNameWithoutExtension($File)
            $Database = Read-Host "Database adı (default: $DefaultDb)"
            if ([string]::IsNullOrWhiteSpace($Database)) {
                $Database = $DefaultDb
            }

            $confirm = Read-Host "[$Database] restore edilsin mi? (y/n)"
            if ($confirm -ne "y") { break }

            $BackupFileName = [System.IO.Path]::GetFileName($File)

            Write-Host "📦 Backup container içine kopyalanıyor..."
            docker cp $File ${Container}:/var/opt/mssql/$BackupFileName

            $containerPath = "/var/opt/mssql/$BackupFileName"

            Write-Host "🔎 Logical isimler alınıyor..."
            $logical = Get-LogicalNames $containerPath
            $dataLogical = $logical[0]
            $logLogical  = $logical[1]

            if (-not $dataLogical -or -not $logLogical) {
                Write-Host "❌ Logical isimler alınamadı!" -ForegroundColor Red
                break
            }

            $restoreQuery = @"
RESTORE DATABASE [$Database]
FROM DISK = N'$containerPath'
WITH REPLACE,
MOVE N'$dataLogical' TO N'/var/opt/mssql/data/$Database.mdf',
MOVE N'$logLogical'  TO N'/var/opt/mssql/data/${Database}_log.ldf'
"@

            RunSql $restoreQuery
            Write-Host "✅ Restore tamamlandı." -ForegroundColor Green
        }

        # ==============================
        # BACKUP (LISTED)
        # ==============================

        "2" {
            EnsureContainer

            $dbList = Get-DatabaseList

            if ($dbList.Count -eq 0) {
                Write-Host "❌ Database bulunamadı!" -ForegroundColor Red
                break
            }

            Write-Host "Backup alınacak database'i seç:" -ForegroundColor DarkBlue
            for ($i = 0; $i -lt $dbList.Count; $i++) {
                Write-Host "$($i+1)) $($dbList[$i])" -ForegroundColor Cyan
            }

            $choiceDb = Read-Host "Seçim yap"
            Write-Host ""

            if ($choiceDb -notmatch '^\d+$' -or
                [int]$choiceDb -lt 1 -or
                [int]$choiceDb -gt $dbList.Count) {
                Write-Host "❌ Geçersiz seçim!" -ForegroundColor Red
                break
            }

            $Database = $dbList[$choiceDb-1]
            $BackupFileName = "$Database-$(Get-Date -Format yyyyMMddHHmmss).bak"

            $confirm = Read-Host "[$Database] backup alınsın mı? (y/n)"
            if ($confirm -ne "y") { break }

            RunSql "BACKUP DATABASE [$Database] TO DISK = '/var/opt/mssql/$BackupFileName' WITH FORMAT"
            docker cp ${Container}:/var/opt/mssql/$BackupFileName ./$BackupFileName

            Write-Host "✅ Backup tamamlandı: $BackupFileName" -ForegroundColor Green
        }

        # ==============================
        # LIST DATABASES
        # ==============================

        "3" {
            EnsureContainer
            
            $dbList = Get-DatabaseList

            if ($dbList.Count -eq 0) {
                Write-Host "❌ Database bulunamadı!" -ForegroundColor Red
                break
            }

            Write-Host "Database List:" -ForegroundColor DarkBlue
            for ($i = 0; $i -lt $dbList.Count; $i++) {
                Write-Host "- $($dbList[$i])" -ForegroundColor White
            }
        }

        # ==============================
        # DROP (LISTED)
        # ==============================

        "4" {
            EnsureContainer

            $dbList = Get-DatabaseList

            if ($dbList.Count -eq 0) {
                Write-Host "❌ Database bulunamadı!" -ForegroundColor Red
                break
            }

            Write-Host "Silinecek database'i seç:" -ForegroundColor Blue
            for ($i = 0; $i -lt $dbList.Count; $i++) {
                Write-Host "$($i+1)) $($dbList[$i])" -ForegroundColor White
            }

            $choiceDb = Read-Host "Seçim yap"
            Write-Host ""

            if ($choiceDb -notmatch '^\d+$' -or
                [int]$choiceDb -lt 1 -or
                [int]$choiceDb -gt $dbList.Count) {
                Write-Host "❌ Geçersiz seçim!" -ForegroundColor Red
                break
            }

            $Database = $dbList[$choiceDb-1]

            $confirm = Read-Host "[$Database] silinsin mi? (y/n)"
            if ($confirm -ne "y") { break }

            RunSql "ALTER DATABASE [$Database] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;"
            RunSql "DROP DATABASE [$Database];"

            Write-Host "[$Database] silindi." -ForegroundColor Green
        }

        "5" {
            $newContainer = Select-MssqlContainer
            if ($newContainer) {
                $Container = $newContainer
                Write-Host "✅ Yeni container seçildi: $Container" -ForegroundColor Green

                Ask-Credentials
            }
        }

        "6" {
            Write-Host "👋 Çıkılıyor..." -ForegroundColor Green
            return
        }

        default {
            Write-Host "Geçersiz seçim!" -ForegroundColor Red
        }
    }
}
