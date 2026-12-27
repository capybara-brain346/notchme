---
name: test-notchme
description: Live test loop for the Notchme app. Triggers each kind of request and session state, tells the user what to click in the notch, and checks the result. Use for "/test-notchme", with an optional list of test ids or groups.
disable-model-invocation: true
argument-hint: "[all | ids such as A1 Q2 | approvals | questions | plans | tasks | states]"
---

# Test Notchme

Run these tests: `$ARGUMENTS`. If that is empty, run all tests in "Tests that you run".

This session is the test subject. Each test makes a real tool call, so that Claude Code sends real hook events to Notchme. The user answers in the notch.

## Rules

1. Do each test yourself in this session. Do not delegate, except where a test says so. Do not combine tests or run them in parallel.
2. Before each test, write one short line with the test id, what the user must see, and what to click. Then make the tool call in the same message.
3. Run the commands exactly as written. A different command can be approved automatically and show no card.
4. Judge the result from what the tool returned and from the files on disk, not from what you expected. Do not repeat or work around a denied call: the denial is the result.
5. If the user clicked a different button than the one you asked for, record `RETRY`, not `FAIL`.
6. Do not edit the source code during the loop. Record the failure and continue.
7. Ask nothing between tests. The user reports visual defects at the end.

## Before the first test

Run `pgrep -x Notchme`. If it prints nothing, tell the user to open Notchme, and stop.

Then run `mkdir -p .build/notchme-test`. It must show a card: ask the user to click **Allow**. If the command runs with no card, the permission mode approves commands by itself. Tell the user to start again with `claude --permission-mode default`, and stop.

## Tests that you run

### approvals

| Id | Do this | User sees and clicks | Pass when |
| --- | --- | --- | --- |
| A1 | Bash: `touch .build/notchme-test/allow` | "Run this command?" with the full command. **Allow** | The file exists |
| A2 | Bash: `touch .build/notchme-test/deny` | Same card. **Deny** | The call is denied, the file does not exist, and you can continue |
| A3 | Bash: a `cat > .build/notchme-test/long.txt <<'EOF'` heredoc with 30 numbered lines | "Scroll to see all 32 lines", and the last line after a scroll. **Allow** | The file has 30 lines |
| A4 | Write tool: `.build/notchme-test/write.txt`, content `ok` | "Allow Write?" with the file path. **Allow** | The file contains `ok` |
| A5 | Bash: `touch .build/notchme-test/terminal` | A card. Do not click it: answer **Yes in the terminal** | The file exists, and the user confirms at the end that the card went away |
| A6 | Agent tool, two calls in one message, `subagent_type: general-purpose`, `model: sonnet`, in the background. Each runs one Bash command: `touch .build/notchme-test/sub1` and `touch .build/notchme-test/sub2` | "1 of 2" when both wait. **Allow** the first, **Deny** the second | Exactly one of the two files exists |
| A7 | Bash: `swift package dump-package > /dev/null`, two times, one after the other | One card. **Always allow** | The second call shows no card. Then read `.claude/settings.local.json` and name the rule that was added. If no rule was added, record that |

Run A7 last in this group: its rule changes the later behavior.

### questions

Use the AskUserQuestion tool. After each one, print the exact answer that you received.

| Id | Do this | User sees and clicks | Pass when |
| --- | --- | --- | --- |
| Q1 | One question, single choice: Red, Green, Blue | Radio buttons, Submit disabled until a choice. **Green**, Submit | The answer is `Green` |
| Q2 | One question, `multiSelect: true`: Swift, Rust, Go, Zig | Checkboxes. **Swift and Go**, Submit | The answer has Swift and Go only |
| Q3 | One question, single choice: Tea, Coffee | **Other**, type `hot water, no sugar`, Submit | The answer is that text, not cut at the comma |
| Q4 | Two questions in one call: size (Small, Large) and extras (`multiSelect`: Milk, Sugar) | Submit stays disabled until both have an answer. **Large**, then **Milk** plus **Other** `honey` | Each answer belongs to the correct question |

### plans

| Id | Do this | User sees and clicks | Pass when |
| --- | --- | --- | --- |
| P1 | Enter plan mode with EnterPlanMode. Make a 25-step dummy plan about sorting books, with a heading and a list. Submit it with ExitPlanMode | "Approve this plan?" with the full plan and a scroll hint. **Keep planning** | The call is denied and you are still in plan mode |
| P2 | Change the plan to 3 steps and submit it again | The new text, not the old text. **Approve** | Plan mode ends |

If EnterPlanMode shows its own card, ask for **Allow** and note it. Do not implement the plan.

### tasks

| Id | Do this | User sees | Pass when |
| --- | --- | --- | --- |
| T1 | Make a list of 4 dummy tasks with your task-list tool, and complete them one at a time with `python3 -c "import time; time.sleep(4)"` between them | In the open row: "1 / 4 tasks", then 2, 3 and 4, with a blue bar | The user confirms the count at the end |

Use the tool that you have, and record its name. Notchme reads `TodoWrite`, `TaskCreate` and `TaskUpdate`. With no task-list tool, record `SKIP`.

### states

| Id | Do this | User sees | Pass when |
| --- | --- | --- | --- |
| S1 | Bash: `python3 -c "import time; time.sleep(8)"` | **Allow**, then a blue ring, the command in the row and a time that counts up | The user confirms at the end |
| S2 | Bash: `python3 -c "raise SystemExit(1)"` | **Allow**. The row stays Working: a failed tool is not a failed session | You continue as usual |
| S3 | Run the script below in one Bash call | **Allow**, then two new rows for about 20 seconds: a red cross with "Synthetic API error" and a gray square. Then both rows go away | The user confirms at the end |

```bash
H="$HOME/Library/Application Support/Notchme/bin/notch-hook"
echo '{"session_id":"notchme-test-failed","hook_event_name":"UserPromptSubmit","prompt":"Synthetic failed session"}' | "$H" --source claude
echo '{"session_id":"notchme-test-failed","hook_event_name":"StopFailure","error":"Synthetic API error"}' | "$H" --source claude
echo '{"session_id":"notchme-test-stopped","hook_event_name":"UserPromptSubmit","prompt":"Synthetic stopped session"}' | "$H" --source claude
echo '{"session_id":"notchme-test-stopped","hook_event_name":"Interrupt"}' | "$H" --source claude
python3 -c "import time; time.sleep(20)"
echo '{"session_id":"notchme-test-failed","hook_event_name":"SessionEnd"}' | "$H" --source claude
echo '{"session_id":"notchme-test-stopped","hook_event_name":"SessionEnd"}' | "$H" --source claude
```

## Finish

1. Remove `.build/notchme-test`. If A7 added a rule to `.claude/settings.local.json`, remove only that rule.
2. Print a table: id, `PASS` / `FAIL` / `RETRY` / `SKIP` / `CONFIRM`, and what you observed. Use `CONFIRM` for each result that only the user could see.
3. Ask the user to confirm the `CONFIRM` rows and to report visual defects.
4. Print the command to run the failed tests again, for example `/test-notchme A3 Q4`.
5. If all tests ran, print the table of the next section for the user.

The final message is also a test: when the turn ends, the row must show a green check, and a "Show more" button for this long message.

## Tests that the user runs

These stop or end the session, so they need a second one. Start it in another terminal with `claude --permission-mode default`. Give it this prompt for U1 to U4:

> Run this Bash command, alone and in the foreground: `python3 -c "import time; time.sleep(100)"`. Then run `date > .build/after-stop.txt`.

The tests are independent: send the prompt again for each one.

| Id | Do this | Pass when |
| --- | --- | --- |
| U1 | While the card waits, click **Clear** on its row | The card and the row go away, and the terminal prompt still works |
| U2 | While the card waits, click **Stop** | The turn ends, and the row shows a gray square |
| U3 | Run `rm -f .build/after-stop.txt` first. Allow the command. Click **Stop** while it runs, then do nothing | "Stopping…" shows. After the command ends, `after-stop.txt` is not written and the row shows a gray square |
| U4 | Allow the command. Click **Stop**, wait 10 seconds, click **Kill**. First choose Cancel, then click Kill again and confirm | Kill shows only after 10 seconds. Cancel does nothing. Confirm ends the process and removes the row |
| U5 | Send a prompt, then press Esc in the terminal | The row shows a gray square |
| U6 | Click **Clear** on a finished row, then send a new prompt in that session | The row goes away, then comes back |
| U7 | Type `/exit` in the terminal | The row goes away |
| U8 | Quit Notchme while a card waits. Then open it again | The terminal prompt still works while the app is closed. New events show after it opens |
| U9 | Menu bar item: **Uninstall hooks**, then **Reinstall hooks**. In the theme skill dialogs click **Yes**, select each box, then **Install Selected** | `grep -c "notch-hook --source" ~/.claude/settings.json` gives 0, then 13. Your other hooks do not change |
| U10 | Hover to open the panel, and drag its three dots to the right edge. Then drag the strip to the left edge, and the three dots back to the top. Quit and open Notchme while it is at a side | Three white zones and a chip show during a drag, never at the bottom. The panel goes to the nearest zone, the strip is vertical at a side, and the edge stays after the restart |
