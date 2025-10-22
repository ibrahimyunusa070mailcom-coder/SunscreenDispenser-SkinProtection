;; Product Freshness Monitor Contract
;; Track expiration dates, temperature exposure, and coordinate replacement of degraded products

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-invalid-date (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-product-expired (err u304))
(define-constant err-already-flagged (err u305))

;; Temperature thresholds (in Celsius * 10 for precision)
(define-constant temp-normal u250) ;; 25C
(define-constant temp-warning u350) ;; 35C
(define-constant temp-critical u450) ;; 45C

;; Data Variables
(define-data-var batch-nonce uint u0)
(define-data-var inspection-nonce uint u0)

;; Data Maps
(define-map product-batches
  uint
  {
    batch-number: (string-ascii 50),
    location-id: uint,
    manufacturing-date: uint,
    expiration-date: uint,
    quantity: uint,
    spf-level: uint,
    status: (string-ascii 20),
    flagged-for-replacement: bool
  }
)

(define-map temperature-logs
  uint
  {
    batch-id: uint,
    temperature: uint,
    timestamp: uint,
    duration: uint,
    recorder: principal
  }
)

(define-map location-batches
  uint
  (list 100 uint)
)

(define-map batch-temperature-history
  uint
  (list 50 uint)
)

(define-map quality-inspections
  uint
  {
    batch-id: uint,
    inspector: principal,
    passed: bool,
    notes: (string-utf8 256),
    timestamp: uint
  }
)

(define-map authorized-inspectors
  principal
  bool
)

;; Read-only functions
(define-read-only (get-batch (batch-id uint))
  (map-get? product-batches batch-id)
)

(define-read-only (get-temperature-log (log-id uint))
  (map-get? temperature-logs log-id)
)

(define-read-only (get-location-batches (location-id uint))
  (default-to (list) (map-get? location-batches location-id))
)

(define-read-only (get-batch-temperature-history (batch-id uint))
  (default-to (list) (map-get? batch-temperature-history batch-id))
)

(define-read-only (is-batch-expired (batch-id uint))
  (match (map-get? product-batches batch-id)
    batch (ok (> stacks-block-height (get expiration-date batch)))
    err-not-found
  )
)

(define-read-only (needs-replacement (batch-id uint))
  (match (map-get? product-batches batch-id)
    batch (ok (get flagged-for-replacement batch))
    err-not-found
  )
)

(define-read-only (get-quality-inspection (inspection-id uint))
  (map-get? quality-inspections inspection-id)
)

(define-read-only (is-authorized-inspector (inspector principal))
  (default-to false (map-get? authorized-inspectors inspector))
)

(define-read-only (calculate-shelf-life (batch-id uint))
  (match (map-get? product-batches batch-id)
    batch (ok {
      total-days: (- (get expiration-date batch) (get manufacturing-date batch)),
      remaining-days: (if (> (get expiration-date batch) stacks-block-height)
        (- (get expiration-date batch) stacks-block-height)
        u0
      )
    })
    err-not-found
  )
)

;; Private functions
(define-private (add-batch-to-location (location-id uint) (batch-id uint))
  (let (
    (current-list (default-to (list) (map-get? location-batches location-id)))
  )
    (map-set location-batches location-id (unwrap-panic (as-max-len? (append current-list batch-id) u100)))
  )
)

(define-private (add-temp-log-to-batch (batch-id uint) (log-id uint))
  (let (
    (current-list (default-to (list) (map-get? batch-temperature-history batch-id)))
  )
    (map-set batch-temperature-history batch-id (unwrap-panic (as-max-len? (append current-list log-id) u50)))
  )
)

;; Public functions
(define-public (authorize-inspector (inspector principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-inspectors inspector true)
    (ok true)
  )
)

(define-public (register-batch (batch-number (string-ascii 50)) (location-id uint) (manufacturing-date uint) (expiration-date uint) (quantity uint) (spf-level uint))
  (let (
    (batch-id (+ (var-get batch-nonce) u1))
  )
    (asserts! (> expiration-date manufacturing-date) err-invalid-date)
    (asserts! (> quantity u0) err-invalid-date)
    
    (map-set product-batches batch-id {
      batch-number: batch-number,
      location-id: location-id,
      manufacturing-date: manufacturing-date,
      expiration-date: expiration-date,
      quantity: quantity,
      spf-level: spf-level,
      status: "active",
      flagged-for-replacement: false
    })
    
    (add-batch-to-location location-id batch-id)
    (var-set batch-nonce batch-id)
    (ok batch-id)
  )
)

(define-public (log-temperature-exposure (batch-id uint) (temperature uint) (duration uint))
  (let (
    (log-id (+ (var-get inspection-nonce) u1))
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-inspector tx-sender)) err-unauthorized)
    
    (map-set temperature-logs log-id {
      batch-id: batch-id,
      temperature: temperature,
      timestamp: stacks-block-height,
      duration: duration,
      recorder: tx-sender
    })
    
    (add-temp-log-to-batch batch-id log-id)
    (var-set inspection-nonce log-id)
    
    ;; Auto-flag if temperature is critical
    (if (>= temperature temp-critical)
      (begin
        (map-set product-batches batch-id (merge batch {
          flagged-for-replacement: true,
          status: "degraded"
        }))
        (ok log-id)
      )
      (ok log-id)
    )
  )
)

(define-public (flag-for-replacement (batch-id uint) (reason (string-utf8 256)))
  (let (
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-inspector tx-sender)) err-unauthorized)
    (asserts! (not (get flagged-for-replacement batch)) err-already-flagged)
    
    (map-set product-batches batch-id (merge batch {
      flagged-for-replacement: true,
      status: "flagged"
    }))
    (ok true)
  )
)

(define-public (perform-inspection (batch-id uint) (passed bool) (notes (string-utf8 256)))
  (let (
    (inspection-id (+ (var-get inspection-nonce) u1))
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-inspector tx-sender)) err-unauthorized)
    
    (map-set quality-inspections inspection-id {
      batch-id: batch-id,
      inspector: tx-sender,
      passed: passed,
      notes: notes,
      timestamp: stacks-block-height
    })
    
    (var-set inspection-nonce inspection-id)
    
    ;; Update batch status based on inspection
    (if passed
      (map-set product-batches batch-id (merge batch {
        status: "approved"
      }))
      (map-set product-batches batch-id (merge batch {
        status: "failed",
        flagged-for-replacement: true
      }))
    )
    (ok inspection-id)
  )
)

(define-public (mark-batch-disposed (batch-id uint))
  (let (
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-inspector tx-sender)) err-unauthorized)
    
    (map-set product-batches batch-id (merge batch {
      status: "disposed",
      quantity: u0
    }))
    (ok true)
  )
)

(define-public (update-batch-quantity (batch-id uint) (new-quantity uint))
  (let (
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-inspector tx-sender)) err-unauthorized)
    
    (map-set product-batches batch-id (merge batch {
      quantity: new-quantity
    }))
    (ok true)
  )
)

(define-public (extend-expiration (batch-id uint) (additional-blocks uint))
  (let (
    (batch (unwrap! (map-get? product-batches batch-id) err-not-found))
    (current-expiry (get expiration-date batch))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set product-batches batch-id (merge batch {
      expiration-date: (+ current-expiry additional-blocks)
    }))
    (ok true)
  )
)

;; title: product-freshness-monitor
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

