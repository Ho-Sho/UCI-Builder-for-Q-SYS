@echo off
:: %1 workspaceFolder             C:\qsys_plugins\plugin
:: %2 workspaceFolderBasename     plugin

set "source_folder=%~1"
set "plugin_folder=%~2"
set "dest_folder=%USERPROFILE%\Documents\QSC\Q-Sys Designer\Plugins\%plugin_folder%"

if not exist "%dest_folder%" mkdir "%dest_folder%"
:: This line writes/overwrites any existing file without locking it
::      This introduced errors where on a file changed notification, TYPE wasn't finished, and QSD would see a partial script and
::      throw an error. It would recover on the subsequent file changed notifications when the file was completely written.
:: TYPE "C:\plugins-layout-test\%1\%1.qplug" > "%userprofile%\Documents\QSC\Q-Sys Designer\Plugins\%1\%1.qplug"

:: As a solution, this line was added to write/overwrite files and lock them so that QSD couldn't access them until it was finished.
::      QSD was then throwing an access error while the file was being written, so I added code in C# to catch access denied errors,
::      in favour of waiting for the next changed notification that allowed the file to be read (i.e. file copying finished)
:: Overwrite copy is performed without file locking.

:: Copy the file
copy /Y "%source_folder%\%plugin_folder%.qplug" "%dest_folder%\%plugin_folder%.qplug" || echo Error occurred.

if errorlevel 1 (
    echo Error: Failed to copy the file.
    echo Source: "%source_folder%\%plugin_folder%.qplug"
    echo Destination: "%dest_folder%\%plugin_folder%.qplug"
) else (
    echo File copied successfully.
)