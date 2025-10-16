;; Penso Pension Token Contract
;; Manages tokenized pension shares for the micro-pension system
;; Implements SIP-010 fungible token standard

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant TOKEN_NAME "Penso Pension Token")
(define-constant TOKEN_SYMBOL "PPT")
(define-constant TOKEN_DECIMALS u6)
(define-constant TOKEN_URI u"https://penso.finance/token-metadata.json")

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u1000))
(define-constant ERR_INSUFFICIENT_BALANCE (err u1001))
(define-constant ERR_INVALID_AMOUNT (err u1002))
(define-constant ERR_TOKEN_TRANSFER_FAILED (err u1003))
(define-constant ERR_INVALID_RECIPIENT (err u1004))
(define-constant ERR_TOKEN_FROZEN (err u1005))
(define-constant ERR_MINTING_DISABLED (err u1006))
(define-constant ERR_BURNING_DISABLED (err u1007))
(define-constant ERR_INVALID_TOKEN_ID (err u1008))

;; Token supply constants
(define-constant MAX_SUPPLY u1000000000000000) ;; 1 billion tokens with 6 decimals
(define-constant INITIAL_SUPPLY u0)

;; Contract state variables
(define-data-var total-supply uint INITIAL_SUPPLY)
(define-data-var token-frozen bool false)
(define-data-var minting-enabled bool true)
(define-data-var burning-enabled bool true)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Token balances and allowances
(define-map balances principal uint)
(define-map allowances { owner: principal, spender: principal } uint)

;; Token holder information
(define-map token-holder-data
  principal
  {
    first-mint-block: uint,
    last-mint-block: uint,
    total-minted: uint,
    total-burned: uint,
    transfer-count: uint
  }
)

;; Token metadata
(define-map token-metadata
  uint
  {
    name: (string-ascii 50),
    symbol: (string-ascii 10),
    decimals: uint,
    total-supply: uint,
    token-uri: (optional (string-utf8 256))
  }
)

;; Initialize token metadata
(map-set token-metadata u0 {
  name: TOKEN_NAME,
  symbol: TOKEN_SYMBOL,
  decimals: TOKEN_DECIMALS,
  total-supply: INITIAL_SUPPLY,
  token-uri: (some u"https://penso.finance/token-metadata.json")
})

;; SIP-010 Standard Functions

(define-public (transfer (amount uint) (from principal) (to principal) (memo (optional (buff 34))))
  (begin
    ;; Check if token is frozen
    (asserts! (not (var-get token-frozen)) ERR_TOKEN_FROZEN)
    
    ;; Check authorization
    (asserts! (or (is-eq tx-sender from) (is-eq tx-sender (var-get contract-admin))) ERR_UNAUTHORIZED)
    
    ;; Check valid amount and recipient
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq from to)) ERR_INVALID_RECIPIENT)
    
    ;; Check sufficient balance
    (let ((from-balance (get-balance from)))
      (asserts! (>= from-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update balances
      (set-balance from (- from-balance amount))
      (set-balance to (+ (get-balance to) amount))
      
      ;; Update token holder transfer count
      (update-transfer-count from)
      
      ;; Print transfer event
      (print {
        type: "transfer",
        from: from,
        to: to,
        amount: amount,
        memo: memo
      })
      
      (ok true)
    )
  )
)

(define-read-only (get-name)
  (ok TOKEN_NAME)
)

(define-read-only (get-symbol)
  (ok TOKEN_SYMBOL)
)

(define-read-only (get-decimals)
  (ok TOKEN_DECIMALS)
)

(define-read-only (get-balance (account principal))
  (default-to u0 (map-get? balances account))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-token-uri)
  (ok (some TOKEN_URI))
)

;; Extended functions for pension system

(define-public (mint (recipient principal) (amount uint))
  (begin
    ;; Check authorization (only contract admin can mint)
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    
    ;; Check if minting is enabled
    (asserts! (var-get minting-enabled) ERR_MINTING_DISABLED)
    
    ;; Check valid amount and recipient
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq recipient tx-sender)) ERR_INVALID_RECIPIENT)
    
    ;; Check total supply limit
    (let (
      (new-total-supply (+ (var-get total-supply) amount))
      (current-balance (get-balance recipient))
    )
      (asserts! (<= new-total-supply MAX_SUPPLY) ERR_INVALID_AMOUNT)
      
      ;; Update recipient balance
      (set-balance recipient (+ current-balance amount))
      
      ;; Update total supply
      (var-set total-supply new-total-supply)
      
      ;; Update token holder data
      (update-holder-mint-data recipient amount)
      
      ;; Print mint event
      (print {
        type: "mint",
        recipient: recipient,
        amount: amount,
        new-balance: (+ current-balance amount),
        new-total-supply: new-total-supply
      })
      
      (ok true)
    )
  )
)

(define-public (burn (amount uint))
  (begin
    ;; Check if burning is enabled
    (asserts! (var-get burning-enabled) ERR_BURNING_DISABLED)
    
    ;; Check valid amount
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Check sufficient balance
    (let (
      (current-balance (get-balance tx-sender))
      (new-total-supply (- (var-get total-supply) amount))
    )
      (asserts! (>= current-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update sender balance
      (set-balance tx-sender (- current-balance amount))
      
      ;; Update total supply
      (var-set total-supply new-total-supply)
      
      ;; Update token holder data
      (update-holder-burn-data tx-sender amount)
      
      ;; Print burn event
      (print {
        type: "burn",
        burner: tx-sender,
        amount: amount,
        new-balance: (- current-balance amount),
        new-total-supply: new-total-supply
      })
      
      (ok true)
    )
  )
)

;; Allowance functions for future DeFi integrations
(define-public (approve (spender principal) (amount uint))
  (begin
    (asserts! (not (is-eq tx-sender spender)) ERR_INVALID_RECIPIENT)
    
    (map-set allowances { owner: tx-sender, spender: spender } amount)
    
    (print {
      type: "approve",
      owner: tx-sender,
      spender: spender,
      amount: amount
    })
    
    (ok true)
  )
)

(define-public (transfer-from (amount uint) (owner principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (current-allowance (get-allowance owner tx-sender))
    (owner-balance (get-balance owner))
  )
    ;; Check token not frozen
    (asserts! (not (var-get token-frozen)) ERR_TOKEN_FROZEN)
    
    ;; Check valid amount
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Check sufficient allowance
    (asserts! (>= current-allowance amount) ERR_UNAUTHORIZED)
    
    ;; Check sufficient balance
    (asserts! (>= owner-balance amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update allowance
    (map-set allowances { owner: owner, spender: tx-sender } (- current-allowance amount))
    
    ;; Update balances
    (set-balance owner (- owner-balance amount))
    (set-balance recipient (+ (get-balance recipient) amount))
    
    ;; Update transfer count
    (update-transfer-count owner)
    
    (print {
      type: "transfer-from",
      owner: owner,
      recipient: recipient,
      amount: amount,
      spender: tx-sender,
      memo: memo
    })
    
    (ok true)
  )
)

(define-read-only (get-allowance (owner principal) (spender principal))
  (default-to u0 (map-get? allowances { owner: owner, spender: spender }))
)

;; Helper functions
(define-private (set-balance (account principal) (amount uint))
  (map-set balances account amount)
)

(define-private (update-holder-mint-data (holder principal) (amount uint))
  (let (
    (current-data (map-get? token-holder-data holder))
  )
    (match current-data
      holder-info
      ;; Update existing holder
      (map-set token-holder-data holder {
        first-mint-block: (get first-mint-block holder-info),
        last-mint-block: burn-block-height,
        total-minted: (+ (get total-minted holder-info) amount),
        total-burned: (get total-burned holder-info),
        transfer-count: (get transfer-count holder-info)
      })
      ;; Create new holder
      (map-set token-holder-data holder {
        first-mint-block: burn-block-height,
        last-mint-block: burn-block-height,
        total-minted: amount,
        total-burned: u0,
        transfer-count: u0
      })
    )
  )
)

(define-private (update-holder-burn-data (holder principal) (amount uint))
  (match (map-get? token-holder-data holder)
    current-data
    (map-set token-holder-data holder {
      first-mint-block: (get first-mint-block current-data),
      last-mint-block: (get last-mint-block current-data),
      total-minted: (get total-minted current-data),
      total-burned: (+ (get total-burned current-data) amount),
      transfer-count: (get transfer-count current-data)
    })
    ;; If no data exists, create minimal entry with burned amount
    (map-set token-holder-data holder {
      first-mint-block: u0,
      last-mint-block: u0,
      total-minted: u0,
      total-burned: amount,
      transfer-count: u0
    })
  )
)

(define-private (update-transfer-count (holder principal))
  (let (
    (current-data (map-get? token-holder-data holder))
  )
    (match current-data
      holder-info
      (map-set token-holder-data holder {
        first-mint-block: (get first-mint-block holder-info),
        last-mint-block: (get last-mint-block holder-info),
        total-minted: (get total-minted holder-info),
        total-burned: (get total-burned holder-info),
        transfer-count: (+ (get transfer-count holder-info) u1)
      })
      ;; If no data exists, create minimal entry
      (map-set token-holder-data holder {
        first-mint-block: u0,
        last-mint-block: u0,
        total-minted: u0,
        total-burned: u0,
        transfer-count: u1
      })
    )
  )
)

;; Read-only functions for token holder information
(define-read-only (get-token-holder-data (holder principal))
  (map-get? token-holder-data holder)
)

(define-read-only (get-holder-stats (holder principal))
  (match (map-get? token-holder-data holder)
    holder-info
    (ok {
      balance: (get-balance holder),
      first-mint-block: (get first-mint-block holder-info),
      last-mint-block: (get last-mint-block holder-info),
      total-minted: (get total-minted holder-info),
      total-burned: (get total-burned holder-info),
      transfer-count: (get transfer-count holder-info),
      net-tokens: (- (get total-minted holder-info) (get total-burned holder-info))
    })
    (err u404)
  )
)

;; Admin functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

(define-public (freeze-token)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set token-frozen true)
    (ok true)
  )
)

(define-public (unfreeze-token)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set token-frozen false)
    (ok true)
  )
)

(define-public (toggle-minting (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set minting-enabled enabled)
    (ok true)
  )
)

(define-public (toggle-burning (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set burning-enabled enabled)
    (ok true)
  )
)

;; Emergency functions
(define-public (emergency-transfer (amount uint) (from principal) (to principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (asserts! (var-get token-frozen) ERR_TOKEN_FROZEN)
    
    (let (
      (from-balance (get-balance from))
    )
      (asserts! (>= from-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      (set-balance from (- from-balance amount))
      (set-balance to (+ (get-balance to) amount))
      
      (print {
        type: "emergency-transfer",
        from: from,
        to: to,
        amount: amount,
        admin: tx-sender
      })
      
      (ok true)
    )
  )
)

;; Read-only contract state functions
(define-read-only (is-token-frozen)
  (var-get token-frozen)
)

(define-read-only (is-minting-enabled)
  (var-get minting-enabled)
)

(define-read-only (is-burning-enabled)
  (var-get burning-enabled)
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; title: pension-token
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

