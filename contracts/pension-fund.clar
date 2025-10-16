;; Penso Pension Fund Contract
;; A decentralized micro-pension system for gig workers
;; Handles contributions, vesting, and withdrawals

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_NOT_VESTED (err u103))
(define-constant ERR_CONTRACT_PAUSED (err u104))
(define-constant ERR_WITHDRAWAL_LIMIT (err u105))
(define-constant ERR_INVALID_VESTING_PERIOD (err u106))

;; Minimum contribution amount (1 STX)
(define-constant MIN_CONTRIBUTION u1000000)

;; Maximum emergency withdrawal (10 STX worth)
(define-constant MAX_EMERGENCY_WITHDRAWAL u10000000)

;; Vesting periods in blocks (assuming 10 minutes per block)
(define-constant BLOCKS_PER_MONTH u4320) ;; ~30 days
(define-constant FULL_VESTING_PERIOD (* BLOCKS_PER_MONTH u24)) ;; 24 months
(define-constant EMERGENCY_PENALTY u25) ;; 25% penalty

;; Contract state variables
(define-data-var contract-paused bool false)
(define-data-var total-fund-balance uint u0)
(define-data-var total-contributors uint u0)
(define-data-var total-contributions-made uint u0)
(define-data-var total-withdrawals-made uint u0)

;; Data structures
(define-map contributor-data
  principal
  {
    total-contributed: uint,
    first-contribution-block: uint,
    last-contribution-block: uint,
    total-withdrawn: uint,
    vesting-start-block: uint,
    emergency-withdrawals: uint
  }
)

(define-map contribution-history
  { contributor: principal, contribution-id: uint }
  {
    amount: uint,
    block-height: uint,
    tokens-minted: uint
  }
)

(define-map contributor-contribution-count principal uint)

;; Read-only functions
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-total-fund-balance)
  (var-get total-fund-balance)
)

(define-read-only (get-total-contributors)
  (var-get total-contributors)
)

(define-read-only (get-contributor-data (contributor principal))
  (map-get? contributor-data contributor)
)

(define-read-only (calculate-vesting-percentage (contributor principal))
  (match (map-get? contributor-data contributor)
    contributor-info
    (let (
      (vesting-start (get vesting-start-block contributor-info))
      (blocks-since-vesting (- burn-block-height vesting-start))
    )
      (if (<= blocks-since-vesting u0)
        u0
        (if (>= blocks-since-vesting FULL_VESTING_PERIOD)
          u100
          ;; Linear vesting: percentage = (blocks-passed / total-vesting-blocks) * 100
          (/ (* blocks-since-vesting u100) FULL_VESTING_PERIOD)
        )
      )
    )
    u0 ;; Return 0% if no contributor data found
  )
)

(define-read-only (get-vested-balance (contributor principal))
  (match (map-get? contributor-data contributor)
    contributor-info
    (let (
      (total-contributed (get total-contributed contributor-info))
      (total-withdrawn (get total-withdrawn contributor-info))
      (available-balance (- total-contributed total-withdrawn))
      (vesting-percentage (calculate-vesting-percentage contributor))
    )
      (ok (/ (* available-balance vesting-percentage) u100))
    )
    (ok u0)
  )
)

(define-read-only (get-unvested-balance (contributor principal))
  (match (map-get? contributor-data contributor)
    contributor-info
    (let (
      (total-contributed (get total-contributed contributor-info))
      (total-withdrawn (get total-withdrawn contributor-info))
      (available-balance (- total-contributed total-withdrawn))
      (vesting-percentage (calculate-vesting-percentage contributor))
      (unvested-percentage (- u100 vesting-percentage))
    )
      (ok (/ (* available-balance unvested-percentage) u100))
    )
    (ok u0)
  )
)

(define-read-only (calculate-emergency-penalty (contributor principal) (amount uint))
  (let (
    (unvested-balance-result (get-unvested-balance contributor))
  )
    (if (is-ok unvested-balance-result)
      (let ((unvested-balance (unwrap-panic unvested-balance-result)))
        (if (> amount unvested-balance)
          ;; If withdrawing more than unvested, apply penalty to unvested portion
          (/ (* unvested-balance EMERGENCY_PENALTY) u100)
          ;; Otherwise, apply penalty to the full amount
          (/ (* amount EMERGENCY_PENALTY) u100)
        )
      )
      u0 ;; Return 0 penalty if unable to get unvested balance
    )
  )
)

(define-read-only (get-contribution-history (contributor principal) (contribution-id uint))
  (map-get? contribution-history { contributor: contributor, contribution-id: contribution-id })
)

(define-read-only (get-contributor-contribution-count (contributor principal))
  (default-to u0 (map-get? contributor-contribution-count contributor))
)

;; Public functions
(define-public (contribute (amount uint))
  (let (
    (current-contributor tx-sender)
    (current-block burn-block-height)
    (existing-data (map-get? contributor-data current-contributor))
    (contribution-count (get-contributor-contribution-count current-contributor))
  )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    
    ;; Check minimum contribution
    (asserts! (>= amount MIN_CONTRIBUTION) ERR_INVALID_AMOUNT)
    
    ;; Update or create contributor data
    (match existing-data
      contributor-info
      ;; Update existing contributor
      (begin
        (map-set contributor-data current-contributor
          {
            total-contributed: (+ (get total-contributed contributor-info) amount),
            first-contribution-block: (get first-contribution-block contributor-info),
        last-contribution-block: burn-block-height,
            total-withdrawn: (get total-withdrawn contributor-info),
            vesting-start-block: (get vesting-start-block contributor-info),
            emergency-withdrawals: (get emergency-withdrawals contributor-info)
          }
        )
      )
      ;; Create new contributor
      (begin
        (map-set contributor-data current-contributor
          {
            total-contributed: amount,
            first-contribution-block: burn-block-height,
            last-contribution-block: burn-block-height,
            total-withdrawn: u0,
            vesting-start-block: burn-block-height,
            emergency-withdrawals: u0
          }
        )
        ;; Increment total contributors if this is a new contributor
        (var-set total-contributors (+ (var-get total-contributors) u1))
      )
    )
    
    ;; Record contribution history
    (map-set contribution-history
      { contributor: current-contributor, contribution-id: contribution-count }
      {
        amount: amount,
        block-height: burn-block-height,
        tokens-minted: amount ;; 1:1 ratio initially
      }
    )
    
    ;; Update contribution count
    (map-set contributor-contribution-count current-contributor (+ contribution-count u1))
    
    ;; Update contract totals
    (var-set total-fund-balance (+ (var-get total-fund-balance) amount))
    (var-set total-contributions-made (+ (var-get total-contributions-made) u1))
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount current-contributor (as-contract tx-sender)))
    
    ;; Return success with contribution details
    (ok { 
      contributor: current-contributor,
      amount: amount,
      block-height: current-block,
      total-contributed: (+ (get total-contributed (unwrap! (map-get? contributor-data current-contributor) (err u500))) amount)
    })
  )
)

(define-public (withdraw (amount uint))
  (let (
    (contributor tx-sender)
    (contributor-info (unwrap! (map-get? contributor-data contributor) ERR_UNAUTHORIZED))
    (vested-balance (unwrap! (get-vested-balance contributor) (err u0)))
  )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    
    ;; Check if amount is valid
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Check if sufficient vested balance
    (asserts! (>= vested-balance amount) ERR_NOT_VESTED)
    
    ;; Update contributor data
    (map-set contributor-data contributor
      {
        total-contributed: (get total-contributed contributor-info),
        first-contribution-block: (get first-contribution-block contributor-info),
        last-contribution-block: (get last-contribution-block contributor-info),
        total-withdrawn: (+ (get total-withdrawn contributor-info) amount),
        vesting-start-block: (get vesting-start-block contributor-info),
        emergency-withdrawals: (get emergency-withdrawals contributor-info)
      }
    )
    
    ;; Update contract totals
    (var-set total-fund-balance (- (var-get total-fund-balance) amount))
    (var-set total-withdrawals-made (+ (var-get total-withdrawals-made) u1))
    
    ;; Transfer STX from contract to contributor
    (try! (as-contract (stx-transfer? amount tx-sender contributor)))
    
    (ok {
      contributor: contributor,
      amount: amount,
      remaining-vested: (- vested-balance amount)
    })
  )
)

(define-public (emergency-withdraw (amount uint))
  (let (
    (contributor tx-sender)
    (contributor-info (unwrap! (map-get? contributor-data contributor) ERR_UNAUTHORIZED))
    (total-available (- (get total-contributed contributor-info) (get total-withdrawn contributor-info)))
    (penalty (calculate-emergency-penalty contributor amount))
    (net-withdrawal (- amount penalty))
  )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    
    ;; Check amount limits
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount MAX_EMERGENCY_WITHDRAWAL) ERR_WITHDRAWAL_LIMIT)
    (asserts! (<= amount total-available) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update contributor data
    (map-set contributor-data contributor
      {
        total-contributed: (get total-contributed contributor-info),
        first-contribution-block: (get first-contribution-block contributor-info),
        last-contribution-block: (get last-contribution-block contributor-info),
        total-withdrawn: (+ (get total-withdrawn contributor-info) amount),
        vesting-start-block: (get vesting-start-block contributor-info),
        emergency-withdrawals: (+ (get emergency-withdrawals contributor-info) u1)
      }
    )
    
    ;; Update contract totals (penalty stays in the fund)
    (var-set total-fund-balance (- (var-get total-fund-balance) net-withdrawal))
    
    ;; Transfer net amount (after penalty) to contributor
    (try! (as-contract (stx-transfer? net-withdrawal tx-sender contributor)))
    
    (ok {
      contributor: contributor,
      requested-amount: amount,
      penalty: penalty,
      net-withdrawal: net-withdrawal
    })
  )
)

;; Admin functions
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Emergency admin withdrawal (for contract upgrades or critical issues)
(define-public (admin-emergency-withdrawal (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (var-get contract-paused) ERR_CONTRACT_PAUSED)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set total-fund-balance (- (var-get total-fund-balance) amount))
    (ok amount)
  )
)

;; title: pension-fund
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

