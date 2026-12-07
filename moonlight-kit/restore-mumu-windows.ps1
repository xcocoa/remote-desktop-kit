param([int]$DelaySeconds = 4)

# Sunshine restores the original display mode dd_config_revert_delay (2s)
# after disconnect. Wait for that before restoring MuMu windows.
Start-Sleep -Seconds $DelaySeconds
& 'D:\mumu\MuMu Player 12\nx_main\mumu-cli.exe' control -v all show_window
