;; VaultChain - Scheduled Treasury Release Management
;; Secure time-locked fund distribution system

;; Error codes
(define-constant ERR-ACCESS-DENIED (err u3001))
(define-constant ERR-FUNDS-UNAVAILABLE (err u3002))
(define-constant ERR-VAULT-MISSING (err u3003))
(define-constant ERR-VAULT-DUPLICATE (err u3004))
(define-constant ERR-AMOUNT-INVALID (err u3005))
(define-constant ERR-SCHEDULE-INVALID (err u3006))
(define-constant ERR-RELEASE-PENDING (err u3007))
(define-constant ERR-VAULT-CLOSED (err u3008))
(define-constant ERR-BENEFICIARY-INVALID (err u3009))

;; System administrator
(define-constant SYSTEM-ADMIN tx-sender)

;; Vault status codes
(define-constant STATUS-OPEN u1)
(define-constant STATUS-LOCKED u2)
(define-constant STATUS-CLOSED u3)

;; Minimum schedule interval
(define-constant MIN-SCHEDULE u144)

;; Data storage
(define-map vaults
  { vault-id: uint }
  {
    owner: principal,
    beneficiary: principal,
    release-amount: uint,
    schedule-interval: uint,
    next-unlock: uint,
    vault-status: uint,
    total-released: uint,
    release-counter: uint,
    vault-opened: uint
  }
)

;; Owner vault index
(define-map owner-vaults
  { owner: principal }
  { vault-ids: (list 100 uint) }
)

;; Vault ID generator
(define-data-var vault-id-counter uint u0)

;; System charge (basis points)
(define-data-var system-charge uint u50)

;; System reserves
(define-data-var system-reserves uint u0)

;; Event logging
(define-private (log-vault-opened (id uint) (owner principal) (beneficiary principal) (amount uint))
  (print {
    event: "vault-opened",
    vault-id: id,
    owner: owner,
    beneficiary: beneficiary,
    release-amount: amount,
    block-height: block-height
  })
)

(define-private (log-vault-unlocked (id uint) (amount uint))
  (print {
    event: "vault-unlocked",
    vault-id: id,
    release-amount: amount,
    block-height: block-height
  })
)

;; Query functions
(define-read-only (get-vault (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

(define-read-only (get-owner-vaults (owner principal))
  (default-to { vault-ids: (list) } (map-get? owner-vaults { owner: owner }))
)

(define-read-only (get-vault-counter)
  (var-get vault-id-counter)
)

(define-read-only (get-system-charge)
  (var-get system-charge)
)

(define-read-only (get-system-reserves)
  (var-get system-reserves)
)

(define-read-only (is-vault-unlocked (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault-info
    (and
      (is-eq (get vault-status vault-info) STATUS-OPEN)
      (>= block-height (get next-unlock vault-info))
    )
    false
  )
)

;; Utility functions
(define-private (compute-charge (amount uint))
  (/ (* amount (var-get system-charge)) u10000)
)

(define-private (index-vault-for-owner (owner principal) (vault-id uint))
  (let
    (
      (current-vaults (get vault-ids (get-owner-vaults owner)))
      (updated-list (unwrap-panic (as-max-len? (append current-vaults vault-id) u100)))
    )
    (map-set owner-vaults { owner: owner } { vault-ids: updated-list })
  )
)

;; Core functions

;; Open new vault
(define-public (open-vault (beneficiary principal) (release-amount uint) (schedule-interval uint))
  (let
    (
      (vault-id (+ (var-get vault-id-counter) u1))
      (charge (compute-charge release-amount))
      (total-cost (+ release-amount charge))
    )
    ;; Validate inputs
    (asserts! (> release-amount u0) ERR-AMOUNT-INVALID)
    (asserts! (>= schedule-interval MIN-SCHEDULE) ERR-SCHEDULE-INVALID)
    (asserts! (not (is-eq beneficiary tx-sender)) ERR-BENEFICIARY-INVALID)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR-FUNDS-UNAVAILABLE)
    
    ;; Lock funds
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; First release
    (try! (as-contract (stx-transfer? release-amount tx-sender beneficiary)))
    
    ;; Add to reserves
    (var-set system-reserves (+ (var-get system-reserves) charge))
    
    ;; Create vault
    (map-set vaults
      { vault-id: vault-id }
      {
        owner: tx-sender,
        beneficiary: beneficiary,
        release-amount: release-amount,
        schedule-interval: schedule-interval,
        next-unlock: (+ block-height schedule-interval),
        vault-status: STATUS-OPEN,
        total-released: release-amount,
        release-counter: u1,
        vault-opened: block-height
      }
    )
    
    ;; Index vault
    (index-vault-for-owner tx-sender vault-id)
    
    ;; Update counter
    (var-set vault-id-counter vault-id)
    
    ;; Log
    (log-vault-opened vault-id tx-sender beneficiary release-amount)
    
    (ok vault-id)
  )
)

;; Unlock vault release
(define-public (unlock-vault (vault-id uint))
  (let
    (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-MISSING))
      (owner (get owner vault-info))
      (beneficiary (get beneficiary vault-info))
      (release-amount (get release-amount vault-info))
      (schedule-interval (get schedule-interval vault-info))
      (charge (compute-charge release-amount))
      (total-cost (+ release-amount charge))
    )
    ;; Validate
    (asserts! (is-eq (get vault-status vault-info) STATUS-OPEN) ERR-VAULT-CLOSED)
    (asserts! (>= block-height (get next-unlock vault-info)) ERR-RELEASE-PENDING)
    (asserts! (>= (stx-get-balance owner) total-cost) ERR-FUNDS-UNAVAILABLE)
    
    ;; Lock funds from owner
    (try! (stx-transfer? total-cost owner (as-contract tx-sender)))
    
    ;; Release to beneficiary
    (try! (as-contract (stx-transfer? release-amount tx-sender beneficiary)))
    
    ;; Add to reserves
    (var-set system-reserves (+ (var-get system-reserves) charge))
    
    ;; Update vault
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-info
        {
          next-unlock: (+ block-height schedule-interval),
          total-released: (+ (get total-released vault-info) release-amount),
          release-counter: (+ (get release-counter vault-info) u1)
        }
      )
    )
    
    ;; Log
    (log-vault-unlocked vault-id release-amount)
    
    (ok true)
  )
)

;; Close vault
(define-public (close-vault (vault-id uint))
  (let
    (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-MISSING))
    )
    (asserts! (is-eq tx-sender (get owner vault-info)) ERR-ACCESS-DENIED)
    (asserts! (not (is-eq (get vault-status vault-info) STATUS-CLOSED)) ERR-VAULT-CLOSED)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-info { vault-status: STATUS-CLOSED })
    )
    
    (ok true)
  )
)

;; Lock vault temporarily
(define-public (lock-vault (vault-id uint))
  (let
    (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-MISSING))
    )
    (asserts! (is-eq tx-sender (get owner vault-info)) ERR-ACCESS-DENIED)
    (asserts! (is-eq (get vault-status vault-info) STATUS-OPEN) ERR-VAULT-CLOSED)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-info { vault-status: STATUS-LOCKED })
    )
    
    (ok true)
  )
)

;; Reopen locked vault
(define-public (reopen-vault (vault-id uint))
  (let
    (
      (vault-info (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-MISSING))
      (schedule-interval (get schedule-interval vault-info))
    )
    (asserts! (is-eq tx-sender (get owner vault-info)) ERR-ACCESS-DENIED)
    (asserts! (is-eq (get vault-status vault-info) STATUS-LOCKED) ERR-VAULT-MISSING)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-info 
        { 
          vault-status: STATUS-OPEN,
          next-unlock: (+ block-height schedule-interval)
        }
      )
    )
    
    (ok true)
  )
)

;; Administrative functions

;; Adjust system charge
(define-public (adjust-system-charge (new-charge uint))
  (begin
    (asserts! (is-eq tx-sender SYSTEM-ADMIN) ERR-ACCESS-DENIED)
    (asserts! (<= new-charge u1000) ERR-AMOUNT-INVALID)
    (var-set system-charge new-charge)
    (ok true)
  )
)

;; Withdraw reserves
(define-public (withdraw-reserves (amount uint))
  (begin
    (asserts! (is-eq tx-sender SYSTEM-ADMIN) ERR-ACCESS-DENIED)
    (asserts! (<= amount (var-get system-reserves)) ERR-FUNDS-UNAVAILABLE)
    
    (try! (as-contract (stx-transfer? amount tx-sender SYSTEM-ADMIN)))
    (var-set system-reserves (- (var-get system-reserves) amount))
    
    (ok true)
  )
)

;; Batch unlock vaults
(define-public (batch-unlock-vaults (vault-ids (list 20 uint)))
  (let
    (
      (results (map unlock-vault vault-ids))
    )
    (ok results)
  )
)