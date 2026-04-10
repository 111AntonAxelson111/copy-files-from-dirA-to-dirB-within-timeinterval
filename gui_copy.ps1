
echo "GUI Copy Files A to B" -ForegroundColor Green
echo ""

$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent  # 1. Resolve the directory of the current script
Write-Host "current ps1 script directory: $scriptDir" -ForegroundColor Cyan

$dataFile = Join-Path $scriptDir "data.psdf"  # 2. Build absolute path to data.psdf
$logFile = Join-Path $scriptDir "log.txt"  # 3. Build absolute path to log.psdf
Write-Host "Data file path: $dataFile" -ForegroundColor Cyan
Write-Host "Log file path: $logFile" -ForegroundColor Cyan

if (-not (Test-Path $dataFile)) {#datafile

    $content = @( 
        "last_pathA="
        "last_pathB="
    )

    Set-Content -Path $dataFile -Value $content -Encoding UTF8
}

# logfile  write datetime
Add-Content -Path $logFile -Value "`n`n$(Get-Date)" -Encoding UTF8



echo "--------------------------------------------------"
echo "choose time window to select what files to copy"
echo " [ 0 ] -> move/copy all files in directory"
echo " [ 1 ] -> 1min"
echo " [ 2 ] -> 3min"
echo " [ 3 ] -> 10min"
echo " [ 4 ] -> 30min"
echo " [ 5 ] -> 1h"
echo " [ 6 ] -> 2h"
echo " [ 7 ] -> 5h"
echo " [ 8 ] -> 24h"
echo " [ 9 ] -> last week"
echo " [ 10 ] -> last month"
echo " [ 11 ] -> last year"
echo "--------------------------------------------------"
echo "Now choose a number 0-11" #now we get user input for time window, we will use this later to filter files by last modified time
$choice = Read-Host 
echo "You chose: $choice"

#interpret user choice for time window
switch ($choice) {
    "0" { $minutes = 0 }
    "1" { $minutes = 1 }
    "2" { $minutes = 3 }
    "3" { $minutes = 10 }
    "4" { $minutes = 30 }
    "5" { $minutes = 60 }
    "6" { $minutes = 120 }
    "7" { $minutes = 300 }
    "8" { $minutes = 1440 }
    "9" { $minutes = 10080 }
    "10" { $minutes = 43200 }
    "11" { $minutes = 525600 }
    default {
        Write-Host "Invalid choice. We exit now " -ForegroundColor Yellow
        exit
    }
}










#------------------------------------------------------------------------------
function file_explorer_A {
    param([string]$startPath)

    Add-Type -AssemblyName System.Windows.Forms

    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Select folder we send files from"

    if ($startPath -and (Test-Path $startPath)) {
        $dlg.SelectedPath = $startPath
    }

    $result = $dlg.ShowDialog()

    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        $chosen = $dlg.SelectedPath

        return $chosen
    }

    return "CANCELLED"
}


$last_pathA = (Get-Content $dataFile | Where-Object { $_ -like "last_pathA=*" }) -replace "last_pathA=", "" 

$chosen_pathA = file_explorer_A($last_pathA)
if ($chosen_pathA -eq "CANCELLED") {
    Add-Content -Path $logFile -Value "CANCELLED" -Encoding UTF8
    Write-Host "User cancelled. Exiting." -ForegroundColor Yellow
    exit
}

Add-Content -Path $logFile -Value "chosen pathA$($chosen_pathA)" -Encoding UTF8

$dataContent = Get-Content $dataFile
$newContent = $dataContent | ForEach-Object {
    if ($_ -like "last_pathA=*") {
        "last_pathA=$chosen_pathA"
    } else {
        $_
    }
}
Set-Content -Path $dataFile -Value $newContent -Encoding UTF8 -Force
#------------------------------------------------------------------------------



#------------------------------------------------------------------------------
function file_explorer_B {
    param([string]$endPath)

    Add-Type -AssemblyName System.Windows.Forms

    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Select folder we where the copied files should land."

    if ($endPath -and (Test-Path $endPath)) {
        $dlg.SelectedPath = $endPath
    }

    $result = $dlg.ShowDialog()

    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        $chosen = $dlg.SelectedPath

        return $chosen
    }

    return "CANCELLED"
}


$last_pathB = (Get-Content $dataFile | Where-Object { $_ -like "last_pathB=*" }) -replace "last_pathB=", "" 

$chosen_pathB = file_explorer_B($last_pathB)
if ($chosen_pathB -eq "CANCELLED") {
    Add-Content -Path $logFile -Value "CANCELLED" -Encoding UTF8
    Write-Host "User cancelled. Exiting." -ForegroundColor Yellow
    exit
}
# -------Save last used folder  #update datafile with new last_pathB---------
Add-Content -Path $logFile -Value "chosen pathB$($chosen_pathB)" -Encoding UTF8

$dataContent = Get-Content $dataFile
$newContent = $dataContent | ForEach-Object {
    if ($_ -like "last_pathB=*") {
        "last_pathB=$chosen_pathB"
    } else {
        $_
    }
}
Set-Content -Path $dataFile -Value $newContent -Encoding UTF8 -Force
#------------------------------------------------------------------------------




# Here we now have pathA and pathB and time window in minutes 



#------------------------------------------------------------------------------
# Compute cutoff time
$cutoff = (Get-Date).AddMinutes(-$minutes) 

# Log header
Add-Content -Path $logFile -Value "Scanning pathA ($chosen_pathA) for files newer than $cutoff" -Encoding UTF8

# Get all files in pathA modified within the time window
$filesToCopy = Get-ChildItem -Path $chosen_pathA -File |
    Where-Object { $_.LastWriteTime -gt $cutoff }

if ($filesToCopy.Count -eq 0) {
    Add-Content -Path $logFile -Value "No files found within time window." -Encoding UTF8
    echo "No files found to copy."
}
else {
    foreach ($file in $filesToCopy) {

        $source = $file.FullName
        $destination = Join-Path $chosen_pathB $file.Name

        # Skip if file already exists in pathB
        if (Test-Path $destination) {
            Add-Content -Path $logFile -Value "SKIPPED (exists): $source -> $destination" -Encoding UTF8
            continue
        }

        # Copy file
        Copy-Item -Path $source -Destination $destination -Force

        # Log copy
        Add-Content -Path $logFile -Value "pathA($source)->pathB($destination)" -Encoding UTF8
    }
}




#finally
Start-Process explorer.exe $chosen_pathB
Start-Process explorer.exe $logFile
#------------------------------------------------------------------------------







