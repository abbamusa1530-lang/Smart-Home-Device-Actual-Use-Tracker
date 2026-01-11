;; title: app-vs-physical-button-laziness-tipping-point
;; version: 1.0.0
;; summary: Compare app interactions vs. physical button presses per device.
;; description: Records how often users control a device via app vs. walking to the switch.

;; -----------------------------------------------------------------------------
;; constants
;; -----------------------------------------------------------------------------

;; percentage scale used for laziness index calculations
(define-constant HUNDRED u100)

;; -----------------------------------------------------------------------------
;; data maps
;; -----------------------------------------------------------------------------

;; Per-user, per-device usage counters.
;; - app-count: how many times the user used an app to control the device
;; - physical-count: how many times the user pressed a physical button/switch
(define-map usage
  { user: principal, device-id: (buff 32) }
  {
    app-count: uint,
    physical-count: uint
  })

;; -----------------------------------------------------------------------------
;; private helpers
;; -----------------------------------------------------------------------------

(define-private (get-or-default-usage (user principal) (device-id (buff 32)))
  (default-to
    { app-count: u0, physical-count: u0 }
    (map-get? usage { user: user, device-id: device-id })))

(define-private (update-usage
    (user principal)
    (device-id (buff 32))
    (delta-app uint)
    (delta-physical uint))
  (let
    (
      (current (get-or-default-usage user device-id))
      (new-app (+ (get app-count current) delta-app))
      (new-physical (+ (get physical-count current) delta-physical))
    )
    (begin
      (map-set usage { user: user, device-id: device-id }
        {
          app-count: new-app,
          physical-count: new-physical
        })
      (ok { app-count: new-app, physical-count: new-physical }))))

;; -----------------------------------------------------------------------------
;; public functions
;; -----------------------------------------------------------------------------

;; Record that the caller used the app to control the given device.
(define-public (record-app-interaction (device-id (buff 32)))
  (update-usage tx-sender device-id u1 u0))

;; Record that the caller used a physical button or switch.
(define-public (record-physical-interaction (device-id (buff 32)))
  (update-usage tx-sender device-id u0 u1))

;; -----------------------------------------------------------------------------
;; read-only functions
;; -----------------------------------------------------------------------------

;; Get raw usage counters for a given user and device.
(define-read-only (get-usage (user principal) (device-id (buff 32)))
  (map-get? usage { user: user, device-id: device-id }))

;; Get the total number of interactions (app + physical) for a user and device.
(define-read-only (get-total-interactions (user principal) (device-id (buff 32)))
  (let
    (
      (maybe-usage (map-get? usage { user: user, device-id: device-id }))
    )
    (if (is-none maybe-usage)
        u0
        (let ((u (unwrap-panic maybe-usage)))
          (+ (get app-count u) (get physical-count u))))))

;; Laziness index: percentage of interactions that happen through the app.
;; 0 means "never uses the app"; 100 means "always uses the app".
;; Returns 0 when there is no data.
(define-read-only (get-laziness-index (user principal) (device-id (buff 32)))
  (let
    (
      (maybe-usage (map-get? usage { user: user, device-id: device-id }))
    )
    (if (is-none maybe-usage)
        u0
        (let
          (
            (u (unwrap-panic maybe-usage))
            (app (get app-count u))
            (physical (get physical-count u))
            (total (+ app physical))
          )
          (if (is-eq total u0)
              u0
              (/ (* app HUNDRED) total))))))
