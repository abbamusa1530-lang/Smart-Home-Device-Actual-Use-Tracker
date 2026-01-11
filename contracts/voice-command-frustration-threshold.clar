;; title: voice-command-frustration-threshold
;; version: 1.0.0
;; summary: Track how many times users repeat voice commands before giving up.
;; description: Records voice-command sessions and aggregates per-user frustration metrics.

;; -----------------------------------------------------------------------------
;; constants
;; -----------------------------------------------------------------------------

(define-constant ERR-ATTEMPTS-ZERO u100)
(define-constant ERR-ATTEMPTS-TOO-HIGH u101)

;; upper bound to keep data realistic and protect against spammy inputs
(define-constant MAX-ATTEMPTS u50)

;; -----------------------------------------------------------------------------
;; data vars
;; -----------------------------------------------------------------------------

;; monotonically increasing identifier for each recorded session
(define-data-var next-session-id uint u1)

;; -----------------------------------------------------------------------------
;; data maps
;; -----------------------------------------------------------------------------

;; Individual voice-command sessions.
;; A "session" is one attempt to control some device via voice.
;; - id: unique, sequential id
;; - user: the principal who submitted the record
;; - device-id: opaque identifier for the smart-home device
;; - attempts: number of wake-word repetitions ("Alexa, ALEXA, ALEXA!")
;; - successful: whether the session eventually succeeded
(define-map sessions
  { id: uint }
  {
    user: principal,
    device-id: (buff 32),
    attempts: uint,
    successful: bool
  })

;; Aggregated statistics per user.
;; - total-sessions: how many sessions the user has recorded
;; - total-attempts: sum of all attempts over all sessions
;; - max-attempts: highest attempts value seen in a single session
(define-map user-stats
  { user: principal }
  {
    total-sessions: uint,
    total-attempts: uint,
    max-attempts: uint
  })

;; -----------------------------------------------------------------------------
;; private helpers
;; -----------------------------------------------------------------------------

(define-private (get-or-default-user-stats (user principal))
  (default-to
    { total-sessions: u0, total-attempts: u0, max-attempts: u0 }
    (map-get? user-stats { user: user })))

(define-private (update-user-stats
    (user principal)
    (attempts uint))
  (let
    (
      (current (get-or-default-user-stats user))
      (new-total-sessions (+ (get total-sessions current) u1))
      (new-total-attempts (+ (get total-attempts current) attempts))
      (current-max (get max-attempts current))
      (new-max (if (> attempts current-max) attempts current-max))
    )
    (begin
      (map-set user-stats { user: user }
        {
          total-sessions: new-total-sessions,
          total-attempts: new-total-attempts,
          max-attempts: new-max
        })
      (ok true))))

;; -----------------------------------------------------------------------------
;; public functions
;; -----------------------------------------------------------------------------

;; Record a single voice-command session.
;;
;; Parameters:
;; - device-id: arbitrary identifier for the device (capped at 32 bytes)
;; - attempts: number of wake-word repetitions user made in this session
;; - was-successful: whether the device eventually reacted as intended
;;
;; Returns: (ok session-id) on success, or (err u100/u101) on validation failure.
(define-public (record-session
    (device-id (buff 32))
    (attempts uint)
    (was-successful bool))
  (begin
    (if (is-eq attempts u0)
        (err ERR-ATTEMPTS-ZERO)
        (if (> attempts MAX-ATTEMPTS)
            (err ERR-ATTEMPTS-TOO-HIGH)
            (let
              (
                (session-id (var-get next-session-id))
                (user tx-sender)
              )
              (begin
                (map-set sessions { id: session-id }
                  {
                    user: user,
                    device-id: device-id,
                    attempts: attempts,
                    successful: was-successful
                  })
                (unwrap-panic (update-user-stats user attempts))
                (var-set next-session-id (+ session-id u1))
                (ok session-id)))))))

;; -----------------------------------------------------------------------------
;; read-only functions
;; -----------------------------------------------------------------------------

;; Look up a previously recorded session by id.
(define-read-only (get-session (session-id uint))
  (map-get? sessions { id: session-id }))

;; Fetch aggregate stats for a user.
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user }))

;; Compute the average number of attempts the user needs per session.
;; Returns 0 when no data is available.
(define-read-only (get-user-average-attempts (user principal))
  (let
    (
      (maybe-stats (map-get? user-stats { user: user }))
    )
    (if (is-none maybe-stats)
        u0
        (let
          (
            (stats (unwrap-panic maybe-stats))
            (session-count (get total-sessions stats))
          )
          (if (is-eq session-count u0)
              u0
              (/ (get total-attempts stats) session-count))))))

;; Fetch the maximum attempts ever recorded for the given user.
(define-read-only (get-user-max-attempts (user principal))
  (let
    (
      (maybe-stats (map-get? user-stats { user: user }))
    )
    (if (is-none maybe-stats)
        u0
        (let ((stats (unwrap-panic maybe-stats)))
          (get max-attempts stats)))))
