;; Renewable Energy Farm Shares Contract
;; Enables community members to purchase tokenized shares in solar and wind energy projects
;; and receive proportional revenue from energy production

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-farm-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-insufficient-shares (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-farm-inactive (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-no-earnings (err u107))
(define-constant err-invalid-price (err u108))
(define-constant err-exceeds-max-investment (err u109))
(define-constant err-below-min-investment (err u110))
(define-constant err-transfer-failed (err u111))

;; Data Variables
(define-data-var farm-counter uint u0)
(define-data-var total-revenue-distributed uint u0)
(define-data-var platform-fee-percentage uint u200) ;; 2% represented as 200 basis points
(define-data-var minimum-investment uint u1000000) ;; 1 STX minimum
(define-data-var maximum-investment uint u1000000000) ;; 1000 STX maximum

;; Farm status enumeration
(define-constant status-active u1)
(define-constant status-maintenance u2)
(define-constant status-decommissioned u3)

;; Data Maps
(define-map energy-farms
    { farm-id: uint }
    {
        name: (string-ascii 100),
        farm-type: (string-ascii 20),
        capacity-kw: uint,
        location: (string-ascii 100),
        status: uint,
        total-shares: uint,
        available-shares: uint,
        share-price: uint,
        total-energy-produced: uint,
        total-revenue-generated: uint,
        created-at: uint,
        operator: principal
    }
)

(define-map shareholder-balances
    { farm-id: uint, shareholder: principal }
    { shares: uint, total-invested: uint, last-claim-time: uint }
)

(define-map shareholder-earnings
    { farm-id: uint, shareholder: principal }
    { accumulated-earnings: uint, total-withdrawn: uint }
)

(define-map farm-production-records
    { farm-id: uint, record-id: uint }
    { energy-kwh: uint, revenue-amount: uint, timestamp: uint }
)

(define-map farm-record-counter
    { farm-id: uint }
    { count: uint }
)

;; Private Functions

(define-private (calculate-revenue-share (shares uint) (total-shares uint) (revenue uint))
    (if (is-eq total-shares u0)
        u0
        (/ (* shares revenue) total-shares)
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (is-farm-active (farm-id uint))
    (match (map-get? energy-farms { farm-id: farm-id })
        farm (is-eq (get status farm) status-active)
        false
    )
)

(define-private (get-shareholder-share-count (farm-id uint) (shareholder principal))
    (default-to u0
        (get shares (map-get? shareholder-balances { farm-id: farm-id, shareholder: shareholder }))
    )
)

(define-private (update-farm-shares (farm-id uint) (shares-delta int))
    (match (map-get? energy-farms { farm-id: farm-id })
        farm 
        (let
            (
                (current-available (get available-shares farm))
                (new-available (if (>= shares-delta 0)
                    (+ current-available (to-uint shares-delta))
                    (- current-available (to-uint (* shares-delta -1)))
                ))
            )
            (map-set energy-farms
                { farm-id: farm-id }
                (merge farm { available-shares: new-available })
            )
            (ok true)
        )
        err-farm-not-found
    )
)

;; Public Functions

;; Create a new renewable energy farm
(define-public (create-energy-farm 
    (name (string-ascii 100))
    (farm-type (string-ascii 20))
    (capacity-kw uint)
    (location (string-ascii 100))
    (total-shares uint)
    (share-price uint)
    (operator principal)
)
    (let
        (
            (new-farm-id (+ (var-get farm-counter) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> total-shares u0) err-invalid-amount)
        (asserts! (> share-price u0) err-invalid-price)
        
        (map-set energy-farms
            { farm-id: new-farm-id }
            {
                name: name,
                farm-type: farm-type,
                capacity-kw: capacity-kw,
                location: location,
                status: status-active,
                total-shares: total-shares,
                available-shares: total-shares,
                share-price: share-price,
                total-energy-produced: u0,
                total-revenue-generated: u0,
                created-at: stacks-block-height,
                operator: operator
            }
        )
        
        (map-set farm-record-counter
            { farm-id: new-farm-id }
            { count: u0 }
        )
        
        (var-set farm-counter new-farm-id)
        (ok new-farm-id)
    )
)

;; Purchase shares in an energy farm
(define-public (buy-shares (farm-id uint) (share-count uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
            (share-price (get share-price farm))
            (total-cost (* share-count share-price))
            (current-balance (get-shareholder-share-count farm-id tx-sender))
            (current-data (default-to 
                { shares: u0, total-invested: u0, last-claim-time: stacks-block-height }
                (map-get? shareholder-balances { farm-id: farm-id, shareholder: tx-sender })
            ))
        )
        (asserts! (is-farm-active farm-id) err-farm-inactive)
        (asserts! (> share-count u0) err-invalid-amount)
        (asserts! (<= share-count (get available-shares farm)) err-insufficient-shares)
        (asserts! (>= total-cost (var-get minimum-investment)) err-below-min-investment)
        (asserts! (<= total-cost (var-get maximum-investment)) err-exceeds-max-investment)
        
        (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
        
        (map-set shareholder-balances
            { farm-id: farm-id, shareholder: tx-sender }
            {
                shares: (+ current-balance share-count),
                total-invested: (+ (get total-invested current-data) total-cost),
                last-claim-time: stacks-block-height
            }
        )
        
        (try! (update-farm-shares farm-id (- 0 (to-int share-count))))
        
        (ok true)
    )
)

;; Sell shares back to the contract
(define-public (sell-shares (farm-id uint) (share-count uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
            (current-balance (get-shareholder-share-count farm-id tx-sender))
            (share-price (get share-price farm))
            (refund-amount (* share-count share-price))
            (current-data (unwrap! 
                (map-get? shareholder-balances { farm-id: farm-id, shareholder: tx-sender })
                err-insufficient-shares
            ))
        )
        (asserts! (> share-count u0) err-invalid-amount)
        (asserts! (>= current-balance share-count) err-insufficient-shares)
        
        (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
        
        (map-set shareholder-balances
            { farm-id: farm-id, shareholder: tx-sender }
            (merge current-data { shares: (- current-balance share-count) })
        )
        
        (try! (update-farm-shares farm-id (to-int share-count)))
        
        (ok true)
    )
)

;; Record energy production and revenue
(define-public (record-production (farm-id uint) (energy-kwh uint) (revenue-amount uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
            (record-counter (default-to { count: u0 } (map-get? farm-record-counter { farm-id: farm-id })))
            (new-record-id (+ (get count record-counter) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> energy-kwh u0) err-invalid-amount)
        
        (map-set farm-production-records
            { farm-id: farm-id, record-id: new-record-id }
            {
                energy-kwh: energy-kwh,
                revenue-amount: revenue-amount,
                timestamp: stacks-block-height
            }
        )
        
        (map-set farm-record-counter
            { farm-id: farm-id }
            { count: new-record-id }
        )
        
        (map-set energy-farms
            { farm-id: farm-id }
            (merge farm {
                total-energy-produced: (+ (get total-energy-produced farm) energy-kwh),
                total-revenue-generated: (+ (get total-revenue-generated farm) revenue-amount)
            })
        )
        
        (ok new-record-id)
    )
)

;; Distribute revenue to shareholders
(define-public (distribute-revenue (farm-id uint) (revenue-amount uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
            (platform-fee (calculate-platform-fee revenue-amount))
            (distributable-amount (- revenue-amount platform-fee))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> revenue-amount u0) err-invalid-amount)
        
        (try! (stx-transfer? revenue-amount tx-sender (as-contract tx-sender)))
        
        (var-set total-revenue-distributed (+ (var-get total-revenue-distributed) distributable-amount))
        
        (ok distributable-amount)
    )
)

;; Credit earnings to a specific shareholder
(define-public (credit-shareholder-earnings (farm-id uint) (shareholder principal) (amount uint))
    (let
        (
            (current-earnings (default-to
                { accumulated-earnings: u0, total-withdrawn: u0 }
                (map-get? shareholder-earnings { farm-id: farm-id, shareholder: shareholder })
            ))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        
        (map-set shareholder-earnings
            { farm-id: farm-id, shareholder: shareholder }
            (merge current-earnings {
                accumulated-earnings: (+ (get accumulated-earnings current-earnings) amount)
            })
        )
        
        (ok true)
    )
)

;; Withdraw accumulated earnings
(define-public (withdraw-earnings (farm-id uint))
    (let
        (
            (earnings-data (unwrap! 
                (map-get? shareholder-earnings { farm-id: farm-id, shareholder: tx-sender })
                err-no-earnings
            ))
            (withdrawal-amount (get accumulated-earnings earnings-data))
        )
        (asserts! (> withdrawal-amount u0) err-no-earnings)
        
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
        
        (map-set shareholder-earnings
            { farm-id: farm-id, shareholder: tx-sender }
            {
                accumulated-earnings: u0,
                total-withdrawn: (+ (get total-withdrawn earnings-data) withdrawal-amount)
            }
        )
        
        (ok withdrawal-amount)
    )
)

;; Update farm status
(define-public (update-farm-status (farm-id uint) (new-status uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set energy-farms
            { farm-id: farm-id }
            (merge farm { status: new-status })
        )
        
        (ok true)
    )
)

;; Update share price
(define-public (update-share-price (farm-id uint) (new-price uint))
    (let
        (
            (farm (unwrap! (map-get? energy-farms { farm-id: farm-id }) err-farm-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-price)
        
        (map-set energy-farms
            { farm-id: farm-id }
            (merge farm { share-price: new-price })
        )
        
        (ok true)
    )
)

;; Update investment limits
(define-public (update-investment-limits (min-investment uint) (max-investment uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (< min-investment max-investment) err-invalid-amount)
        
        (var-set minimum-investment min-investment)
        (var-set maximum-investment max-investment)
        
        (ok true)
    )
)

;; Update platform fee
(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee-percentage u1000) err-invalid-amount) ;; Max 10%
        
        (var-set platform-fee-percentage new-fee-percentage)
        
        (ok true)
    )
)

;; Read-Only Functions

(define-read-only (get-farm-details (farm-id uint))
    (ok (map-get? energy-farms { farm-id: farm-id }))
)

(define-read-only (get-shareholder-balance (farm-id uint) (shareholder principal))
    (ok (map-get? shareholder-balances { farm-id: farm-id, shareholder: shareholder }))
)

(define-read-only (get-shareholder-earnings (farm-id uint) (shareholder principal))
    (ok (map-get? shareholder-earnings { farm-id: farm-id, shareholder: shareholder }))
)

(define-read-only (get-production-record (farm-id uint) (record-id uint))
    (ok (map-get? farm-production-records { farm-id: farm-id, record-id: record-id }))
)

(define-read-only (get-total-farms)
    (ok (var-get farm-counter))
)

(define-read-only (get-total-revenue-distributed)
    (ok (var-get total-revenue-distributed))
)

(define-read-only (get-platform-fee-percentage)
    (ok (var-get platform-fee-percentage))
)

(define-read-only (get-investment-limits)
    (ok {
        minimum: (var-get minimum-investment),
        maximum: (var-get maximum-investment)
    })
)

(define-read-only (calculate-share-value (farm-id uint))
    (match (map-get? energy-farms { farm-id: farm-id })
        farm
        (let
            (
                (total-shares (get total-shares farm))
                (total-revenue (get total-revenue-generated farm))
            )
            (ok (if (is-eq total-shares u0)
                u0
                (/ total-revenue total-shares)
            ))
        )
        err-farm-not-found
    )
)

(define-read-only (get-shareholder-ownership-percentage (farm-id uint) (shareholder principal))
    (match (map-get? energy-farms { farm-id: farm-id })
        farm
        (let
            (
                (shareholder-shares (get-shareholder-share-count farm-id shareholder))
                (total-shares (get total-shares farm))
            )
            (ok (if (is-eq total-shares u0)
                u0
                (/ (* shareholder-shares u10000) total-shares) ;; Returns percentage in basis points
            ))
        )
        err-farm-not-found
    )
)

(define-read-only (get-farm-utilization (farm-id uint))
    (match (map-get? energy-farms { farm-id: farm-id })
        farm
        (let
            (
                (total-shares (get total-shares farm))
                (available-shares (get available-shares farm))
                (sold-shares (- total-shares available-shares))
            )
            (ok (if (is-eq total-shares u0)
                u0
                (/ (* sold-shares u10000) total-shares) ;; Returns percentage in basis points
            ))
        )
        err-farm-not-found
    )
)

