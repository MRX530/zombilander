# QA02 — Controls and combat responsiveness

Baseline b444cee5c87447371740292ed6dda28663402f3f. QA01 CI passed. Static inspection and corrections:
- Open-world touch quick taps buffered for 200ms, consumed only on accepted attack; release does not discard tap. Duplicate touch in fire region cannot accidentally claim joystick. Aim memory expires after 450ms, while held aim/fire maintains direction.
- Desktop attack uses unhandled mouse press (UI receives its events first), release clears hold, and taps are buffered. Cursor direction is updated continuously outside UI, including idle. Modal inventory clears held/queued inputs and cancels attack before advancing contact. Entering interior or driving clears stale input; application focus loss clears attack. Direction remains committed at the contact frame.
- World recenter moves camera with player immediately. Exterior and interior walking animation uses measured velocity, not requested input; prevents walking against immovable obstacles. Hordes aim plane follows player height.
- Tests extend existing alpha integration for taps, expiry, independent touches, modal/reset handling. No change to weapon damage, movement speed, wave count or AI. Balance of existing systems is covered by the stabilization audit; expansion phases are cancelled.
- Manual acceptance: PC and iPhone quick tap, held attack, drag while moving, open/close backpack during windup, focus/background, wall slide, chunk crossing and pointer alignment. CI and physical playtest remain separate gates. No device execution performed here.
