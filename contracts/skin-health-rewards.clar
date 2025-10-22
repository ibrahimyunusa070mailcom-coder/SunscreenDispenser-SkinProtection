;; Skin Health Rewards Contract
;; Token incentives for sunscreen donors, station sponsors, and skin cancer awareness volunteers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-insufficient-balance (err u402))
(define-constant err-unauthorized (err u403))
(define-constant err-invalid-amount (err u404))
(define-constant err-already-claimed (err u405))

;; Reward amounts
(define-constant reward-donor u100)
(define-constant reward-sponsor u500)
(define-constant reward-volunteer u50)
(define-constant reward-maintainer u200)

;; Data Variables
(define-data-var contribution-nonce uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var reward-pool uint u1000000)

;; Data Maps
(define-map contributor-balances
  principal
  uint
)

(define-map contributions
  uint
  {
    contributor: principal,
    contribution-type: (string-ascii 20),
    amount: uint,
    timestamp: uint,
    location-id: uint,
    verified: bool
  }
)

(define-map contributor-history
  principal
  (list 100 uint)
)

(define-map sponsor-stations
  principal
  (list 50 uint)
)

(define-map volunteer-activities
  principal
  {
    total-hours: uint,
    events-attended: uint,
    last-activity: uint
  }
)

(define-map reward-claims
  uint
  {
    contributor: principal,
    amount: uint,
    claimed: bool,
    timestamp: uint
  }
)

(define-map authorized-verifiers
  principal
  bool
)

;; Read-only functions
(define-read-only (get-balance (account principal))
  (ok (default-to u0 (map-get? contributor-balances account)))
)

(define-read-only (get-contribution (contribution-id uint))
  (map-get? contributions contribution-id)
)

(define-read-only (get-contributor-history (contributor principal))
  (default-to (list) (map-get? contributor-history contributor))
)

(define-read-only (get-sponsor-stations (sponsor principal))
  (default-to (list) (map-get? sponsor-stations sponsor))
)

(define-read-only (get-volunteer-stats (volunteer principal))
  (map-get? volunteer-activities volunteer)
)

(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (get-reward-pool)
  (ok (var-get reward-pool))
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (calculate-donor-reward (quantity uint))
  (ok (* reward-donor quantity))
)

;; Private functions
(define-private (add-contribution-to-history (contributor principal) (contribution-id uint))
  (let (
    (current-list (default-to (list) (map-get? contributor-history contributor)))
  )
    (map-set contributor-history contributor (unwrap-panic (as-max-len? (append current-list contribution-id) u100)))
  )
)

(define-private (add-station-to-sponsor (sponsor principal) (station-id uint))
  (let (
    (current-list (default-to (list) (map-get? sponsor-stations sponsor)))
  )
    (map-set sponsor-stations sponsor (unwrap-panic (as-max-len? (append current-list station-id) u50)))
  )
)

(define-private (mint-rewards (recipient principal) (amount uint))
  (let (
    (current-balance (default-to u0 (map-get? contributor-balances recipient)))
  )
    (asserts! (<= amount (var-get reward-pool)) err-insufficient-balance)
    (map-set contributor-balances recipient (+ current-balance amount))
    (var-set reward-pool (- (var-get reward-pool) amount))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) amount))
    (ok true)
  )
)

;; Public functions
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers verifier false)
    (ok true)
  )
)

(define-public (record-donation (donor principal) (quantity uint) (location-id uint))
  (let (
    (contribution-id (+ (var-get contribution-nonce) u1))
    (reward-amount (unwrap-panic (calculate-donor-reward quantity)))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    (asserts! (> quantity u0) err-invalid-amount)
    
    (map-set contributions contribution-id {
      contributor: donor,
      contribution-type: "donation",
      amount: quantity,
      timestamp: stacks-block-height,
      location-id: location-id,
      verified: true
    })
    
    (add-contribution-to-history donor contribution-id)
    (var-set contribution-nonce contribution-id)
    (unwrap-panic (mint-rewards donor reward-amount))
    (ok contribution-id)
  )
)

(define-public (register-sponsor (sponsor principal) (station-id uint))
  (let (
    (contribution-id (+ (var-get contribution-nonce) u1))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    
    (map-set contributions contribution-id {
      contributor: sponsor,
      contribution-type: "sponsorship",
      amount: reward-sponsor,
      timestamp: stacks-block-height,
      location-id: station-id,
      verified: true
    })
    
    (add-contribution-to-history sponsor contribution-id)
    (add-station-to-sponsor sponsor station-id)
    (var-set contribution-nonce contribution-id)
    (unwrap-panic (mint-rewards sponsor reward-sponsor))
    (ok contribution-id)
  )
)

(define-public (record-volunteer-activity (volunteer principal) (hours uint) (location-id uint))
  (let (
    (contribution-id (+ (var-get contribution-nonce) u1))
    (current-stats (default-to { total-hours: u0, events-attended: u0, last-activity: u0 } (map-get? volunteer-activities volunteer)))
    (reward-amount (* reward-volunteer hours))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    (asserts! (> hours u0) err-invalid-amount)
    
    (map-set contributions contribution-id {
      contributor: volunteer,
      contribution-type: "volunteer",
      amount: hours,
      timestamp: stacks-block-height,
      location-id: location-id,
      verified: true
    })
    
    (map-set volunteer-activities volunteer {
      total-hours: (+ (get total-hours current-stats) hours),
      events-attended: (+ (get events-attended current-stats) u1),
      last-activity: stacks-block-height
    })
    
    (add-contribution-to-history volunteer contribution-id)
    (var-set contribution-nonce contribution-id)
    (unwrap-panic (mint-rewards volunteer reward-amount))
    (ok contribution-id)
  )
)

(define-public (issue-maintainer-reward (maintainer principal) (station-id uint))
  (let (
    (contribution-id (+ (var-get contribution-nonce) u1))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    
    (map-set contributions contribution-id {
      contributor: maintainer,
      contribution-type: "maintenance",
      amount: reward-maintainer,
      timestamp: stacks-block-height,
      location-id: station-id,
      verified: true
    })
    
    (add-contribution-to-history maintainer contribution-id)
    (var-set contribution-nonce contribution-id)
    (unwrap-panic (mint-rewards maintainer reward-maintainer))
    (ok contribution-id)
  )
)

(define-public (transfer-rewards (recipient principal) (amount uint))
  (let (
    (sender-balance (default-to u0 (map-get? contributor-balances tx-sender)))
    (recipient-balance (default-to u0 (map-get? contributor-balances recipient)))
  )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set contributor-balances tx-sender (- sender-balance amount))
    (map-set contributor-balances recipient (+ recipient-balance amount))
    (ok true)
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)
  )
)

(define-public (verify-contribution (contribution-id uint))
  (let (
    (contribution (unwrap! (map-get? contributions contribution-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-verifier tx-sender)) err-unauthorized)
    
    (map-set contributions contribution-id (merge contribution {
      verified: true
    }))
    (ok true)
  )
)

