// Every configurable value of both driver scripts.
import Foundation
import CoreGraphics

/// The simulated mode (sim/).
let appPath = ".build/debug/Notchme"
let hookPath = ".build/debug/notch-hook"

/// The real mode (real/). The installed app is under test: its hooks connect to its Socket.
let installedAppPath = "/Applications/Notchme.app/Contents/MacOS/Notchme"
let appDomain = "dev.notchme.app"              // UserDefaults domain of the installed app
let piGateKey = "piGate"                       // Config.piGateKey
let agentWait: TimeInterval = 120              // a model turn
let exitWait: TimeInterval = 15
let ptySize = (cols: UInt16(120), rows: UInt16(40))
let claudeModel = "haiku"
/// Settings of the test session only: with Code Mode on, a Bash call is not a call of the Bash tool.
let claudeSettings = #"{"env":{"CLAUDE_CODE_EXPERIMENTAL_CODE_MODE":"0"}}"#
/// Both.
let waitLimit: TimeInterval = 5
/// Longer than Config.requestArmDelay: the Panel ignores clicks right after a request arrives.
let armDelay: TimeInterval = 0.7
/// Away from the Panel and from the screen corners, which can start an action.
let parkedPointer = CGPoint(x: 120, y: 500)
