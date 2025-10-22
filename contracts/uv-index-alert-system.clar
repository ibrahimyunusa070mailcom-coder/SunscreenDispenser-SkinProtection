;; UV Index Alert System Contract
;; Track real-time UV levels, trigger public health alerts, and coordinate peak-hour restocking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-uv-index (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-alert-exists (err u204))

;; UV Index thresholds
(define-constant uv-low u2)
(define-constant uv-moderate u5)
(define-constant uv-high u7)
(define-constant uv-very-high u10)
(define-constant uv-extreme u11)

;; Data Variables
(define-data-var alert-nonce uint u0)
(define-data-var total-alerts uint u0)

;; Data Maps
(define-map uv-readings
  uint
  {
    location-id: uint,
    uv-index: uint,
    timestamp: uint,
    reporter: principal,
    severity: (string-ascii 20)
  }
)

(define-map active-alerts
  uint
  {
    location-id: uint,
    alert-level: (string-ascii 20),
    issued-at: uint,
    expires-at: uint,
    active: bool,
    message: (string-utf8 256)
  }
)

(define-map location-alerts
  uint
  (list 50 uint)
)

(define-map authorized-reporters
  principal
  bool
)

(define-map restock-schedules
  uint
  {
    location-id: uint,
    scheduled-time: uint,
    priority: uint,
    completed: bool
  }
)

;; Read-only functions
(define-read-only (get-uv-reading (reading-id uint))
  (map-get? uv-readings reading-id)
)

(define-read-only (get-alert (alert-id uint))
  (map-get? active-alerts alert-id)
)

(define-read-only (get-location-alerts (location-id uint))
  (default-to (list) (map-get? location-alerts location-id))
)

(define-read-only (is-authorized-reporter (reporter principal))
  (default-to false (map-get? authorized-reporters reporter))
)

(define-read-only (get-alert-count)
  (var-get total-alerts)
)

(define-read-only (calculate-severity (uv-index uint))
  (if (<= uv-index uv-low)
    (ok "low")
    (if (<= uv-index uv-moderate)
      (ok "moderate")
      (if (<= uv-index uv-high)
        (ok "high")
        (if (<= uv-index uv-very-high)
          (ok "very-high")
          (ok "extreme")
        )
      )
    )
  )
)

(define-read-only (should-trigger-alert (uv-index uint))
  (ok (>= uv-index uv-high))
)

(define-read-only (get-restock-schedule (schedule-id uint))
  (map-get? restock-schedules schedule-id)
)

;; Private functions
(define-private (add-alert-to-location (location-id uint) (alert-id uint))
  (let (
    (current-list (default-to (list) (map-get? location-alerts location-id)))
  )
    (map-set location-alerts location-id (unwrap-panic (as-max-len? (append current-list alert-id) u50)))
  )
)

;; Public functions
(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters reporter true)
    (ok true)
  )
)

(define-public (revoke-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters reporter false)
    (ok true)
  )
)

(define-public (submit-uv-reading (location-id uint) (uv-index uint))
  (let (
    (reading-id (+ (var-get alert-nonce) u1))
    (severity (unwrap-panic (calculate-severity uv-index)))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-reporter tx-sender)) err-unauthorized)
    (asserts! (<= uv-index u20) err-invalid-uv-index)
    
    (map-set uv-readings reading-id {
      location-id: location-id,
      uv-index: uv-index,
      timestamp: stacks-block-height,
      reporter: tx-sender,
      severity: severity
    })
    
    (var-set alert-nonce reading-id)
    
    ;; Trigger alert if UV is high
    (if (unwrap-panic (should-trigger-alert uv-index))
      (begin
        (unwrap-panic (create-alert location-id severity))
        (ok reading-id)
      )
      (ok reading-id)
    )
  )
)

(define-public (create-alert (location-id uint) (alert-level (string-ascii 20)))
  (let (
    (alert-id (+ (var-get total-alerts) u1))
    (expires-at (+ stacks-block-height u144)) ;; ~24 hours
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-reporter tx-sender)) err-unauthorized)
    
    (map-set active-alerts alert-id {
      location-id: location-id,
      alert-level: alert-level,
      issued-at: stacks-block-height,
      expires-at: expires-at,
      active: true,
      message: u"High UV levels detected. Seek shade and apply sunscreen."
    })
    
    (add-alert-to-location location-id alert-id)
    (var-set total-alerts alert-id)
    (ok alert-id)
  )
)

(define-public (update-alert-message (alert-id uint) (new-message (string-utf8 256)))
  (let (
    (alert (unwrap! (map-get? active-alerts alert-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set active-alerts alert-id (merge alert {
      message: new-message
    }))
    (ok true)
  )
)

(define-public (deactivate-alert (alert-id uint))
  (let (
    (alert (unwrap! (map-get? active-alerts alert-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-reporter tx-sender)) err-unauthorized)
    
    (map-set active-alerts alert-id (merge alert {
      active: false
    }))
    (ok true)
  )
)

(define-public (schedule-peak-hour-restock (location-id uint) (scheduled-time uint) (priority uint))
  (let (
    (schedule-id (+ (var-get alert-nonce) u1))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-reporter tx-sender)) err-unauthorized)
    
    (map-set restock-schedules schedule-id {
      location-id: location-id,
      scheduled-time: scheduled-time,
      priority: priority,
      completed: false
    })
    
    (ok schedule-id)
  )
)

(define-public (complete-restock (schedule-id uint))
  (let (
    (schedule (unwrap! (map-get? restock-schedules schedule-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-reporter tx-sender)) err-unauthorized)
    
    (map-set restock-schedules schedule-id (merge schedule {
      completed: true
    }))
    (ok true)
  )
)

(define-public (extend-alert (alert-id uint) (additional-blocks uint))
  (let (
    (alert (unwrap! (map-get? active-alerts alert-id) err-not-found))
    (current-expiry (get expires-at alert))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set active-alerts alert-id (merge alert {
      expires-at: (+ current-expiry additional-blocks)
    }))
    (ok true)
  )
)

;; title: uv-index-alert-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

