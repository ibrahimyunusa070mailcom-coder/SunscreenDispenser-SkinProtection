;; Dispenser Location Registry Contract
;; Maps sunscreen stations with product levels, SPF ratings, and high UV exposure zones

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-spf (err u103))
(define-constant err-invalid-quantity (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var station-nonce uint u0)

;; Data Maps
(define-map stations
  uint
  {
    latitude: int,
    longitude: int,
    quantity: uint,
    spf-rating: uint,
    high-uv-zone: bool,
    active: bool,
    operator: principal,
    last-updated: uint
  }
)

(define-map station-operators
  principal
  (list 100 uint)
)

(define-map location-index
  { lat: int, lon: int }
  uint
)

;; Read-only functions
(define-read-only (get-station (station-id uint))
  (map-get? stations station-id)
)

(define-read-only (get-station-count)
  (var-get station-nonce)
)

(define-read-only (get-operator-stations (operator principal))
  (default-to (list) (map-get? station-operators operator))
)

(define-read-only (is-high-uv-zone (station-id uint))
  (match (map-get? stations station-id)
    station (ok (get high-uv-zone station))
    err-not-found
  )
)

(define-read-only (get-station-by-location (latitude int) (longitude int))
  (match (map-get? location-index { lat: latitude, lon: longitude })
    station-id (map-get? stations station-id)
    none
  )
)

(define-read-only (check-inventory-level (station-id uint))
  (match (map-get? stations station-id)
    station (ok {
      quantity: (get quantity station),
      needs-restock: (< (get quantity station) u10)
    })
    err-not-found
  )
)

;; Private functions
(define-private (add-station-to-operator (operator principal) (station-id uint))
  (let (
    (current-list (default-to (list) (map-get? station-operators operator)))
  )
    (map-set station-operators operator (unwrap-panic (as-max-len? (append current-list station-id) u100)))
  )
)

;; Public functions
(define-public (register-station (latitude int) (longitude int) (quantity uint) (spf-rating uint) (high-uv-zone bool))
  (let (
    (station-id (+ (var-get station-nonce) u1))
  )
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (and (>= spf-rating u15) (<= spf-rating u100)) err-invalid-spf)
    (asserts! (is-none (map-get? location-index { lat: latitude, lon: longitude })) err-already-exists)
    
    (map-set stations station-id {
      latitude: latitude,
      longitude: longitude,
      quantity: quantity,
      spf-rating: spf-rating,
      high-uv-zone: high-uv-zone,
      active: true,
      operator: tx-sender,
      last-updated: stacks-block-height
    })
    
    (map-set location-index { lat: latitude, lon: longitude } station-id)
    (add-station-to-operator tx-sender station-id)
    (var-set station-nonce station-id)
    (ok station-id)
  )
)

(define-public (update-inventory (station-id uint) (new-quantity uint))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    (asserts! (> new-quantity u0) err-invalid-quantity)
    
    (map-set stations station-id (merge station {
      quantity: new-quantity,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (update-spf-rating (station-id uint) (new-spf uint))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    (asserts! (and (>= new-spf u15) (<= new-spf u100)) err-invalid-spf)
    
    (map-set stations station-id (merge station {
      spf-rating: new-spf,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (mark-high-uv-zone (station-id uint) (is-high-uv bool))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    
    (map-set stations station-id (merge station {
      high-uv-zone: is-high-uv,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (deactivate-station (station-id uint))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    
    (map-set stations station-id (merge station {
      active: false,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (reactivate-station (station-id uint))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    
    (map-set stations station-id (merge station {
      active: true,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (transfer-operator (station-id uint) (new-operator principal))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    
    (map-set stations station-id (merge station {
      operator: new-operator,
      last-updated: stacks-block-height
    }))
    (add-station-to-operator new-operator station-id)
    (ok true)
  )
)

(define-public (bulk-restock (station-id uint) (additional-quantity uint))
  (let (
    (station (unwrap! (map-get? stations station-id) err-not-found))
    (current-quantity (get quantity station))
  )
    (asserts! (is-eq tx-sender (get operator station)) err-unauthorized)
    (asserts! (> additional-quantity u0) err-invalid-quantity)
    
    (map-set stations station-id (merge station {
      quantity: (+ current-quantity additional-quantity),
      last-updated: stacks-block-height
    }))
    (ok (+ current-quantity additional-quantity))
  )
)

;; title: dispenser-location-registry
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

