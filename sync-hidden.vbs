' 计划任务专用：隐藏运行 sync.bat，避免每 5 分钟弹出 cmd 窗口。
' 由 wscript.exe 启动（GUI 子系统，不创建控制台），sync.bat 的窗口被隐藏。
' 手动同步仍然双击 sync.bat 即可（能看到窗口）。
Option Explicit

Dim shell, rc
Set shell = CreateObject("WScript.Shell")
rc = shell.Run("cmd /c """"E:\deepseek\share-cloud\sync.bat""""", 0, True)
WScript.Quit rc
