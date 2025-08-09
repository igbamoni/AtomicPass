;; AtomicPass Smart Contract
;; A secure atomic pass system for Stacks blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-pass-not-found (err u102))
(define-constant err-pass-expired (err u103))
(define-constant err-pass-already-used (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-pass-exists (err u106))
(define-constant err-invalid-duration (err u107))

;; Data Variables
(define-data-var pass-counter uint u0)
(define-data-var contract-enabled bool true)
(define-data-var base-pass-fee uint u1000000) ;; 1 STX in microSTX

;; Data Maps
(define-map passes
    { pass-id: uint }
    {
        owner: principal,
        created-at: uint,
        expires-at: uint,
        is-used: bool,
        pass-type: (string-ascii 64),
        metadata: (string-ascii 256)
    }
)

(define-map user-passes
    { user: principal }
    { pass-ids: (list 100 uint) }
)

(define-map authorized-operators
    { operator: principal }
    { authorized: bool }
)

(define-map pass-types
    { type-name: (string-ascii 64) }
    {
        fee: uint,
        duration: uint,
        active: bool
    }
)

;; Private Functions
(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-operator)
    (default-to false (get authorized (map-get? authorized-operators { operator: tx-sender })))
)

(define-private (can-manage-contract)
    (or (is-contract-owner) (is-authorized-operator))
)

(define-private (get-next-pass-id)
    (let ((current-id (var-get pass-counter)))
        (var-set pass-counter (+ current-id u1))
        (+ current-id u1)
    )
)

(define-private (add-pass-to-user (user principal) (pass-id uint))
    (let ((current-passes (default-to { pass-ids: (list) } (map-get? user-passes { user: user }))))
        (map-set user-passes
            { user: user }
            { pass-ids: (unwrap! (as-max-len? (append (get pass-ids current-passes) pass-id) u100) false) }
        )
    )
)

;; Read Only Functions
(define-read-only (get-pass-info (pass-id uint))
    (map-get? passes { pass-id: pass-id })
)

(define-read-only (get-user-passes (user principal))
    (get pass-ids (default-to { pass-ids: (list) } (map-get? user-passes { user: user })))
)

(define-read-only (is-pass-valid (pass-id uint))
    (match (map-get? passes { pass-id: pass-id })
        pass-data
        (and
            (not (get is-used pass-data))
            (< burn-block-height (get expires-at pass-data))
        )
        false
    )
)

(define-read-only (get-contract-info)
    {
        owner: contract-owner,
        enabled: (var-get contract-enabled),
        pass-counter: (var-get pass-counter),
        base-fee: (var-get base-pass-fee)
    }
)

(define-read-only (get-pass-type-info (type-name (string-ascii 64)))
    (map-get? pass-types { type-name: type-name })
)

(define-read-only (is-operator-authorized (operator principal))
    (default-to false (get authorized (map-get? authorized-operators { operator: operator })))
)

;; Public Functions

;; Initialize pass types
(define-public (add-pass-type (type-name (string-ascii 64)) (fee uint) (duration uint))
    (begin
        (asserts! (can-manage-contract) err-not-authorized)
        (asserts! (> duration u0) err-invalid-duration)
        (ok (map-set pass-types
            { type-name: type-name }
            {
                fee: fee,
                duration: duration,
                active: true
            }
        ))
    )
)

;; Create a new atomic pass
(define-public (create-pass (pass-type (string-ascii 64)) (metadata (string-ascii 256)))
    (let (
        (pass-id (get-next-pass-id))
        (type-info (unwrap! (map-get? pass-types { type-name: pass-type }) err-pass-not-found))
        (fee (get fee type-info))
        (duration (get duration type-info))
        (expires-at (+ burn-block-height duration))
    )
        (asserts! (var-get contract-enabled) err-not-authorized)
        (asserts! (get active type-info) err-not-authorized)
        (asserts! (>= (stx-get-balance tx-sender) fee) err-insufficient-payment)
        
        ;; Transfer payment
        (try! (stx-transfer? fee tx-sender contract-owner))
        
        ;; Create the pass
        (map-set passes
            { pass-id: pass-id }
            {
                owner: tx-sender,
                created-at: burn-block-height,
                expires-at: expires-at,
                is-used: false,
                pass-type: pass-type,
                metadata: metadata
            }
        )
        
        ;; Add to user's pass list
        (add-pass-to-user tx-sender pass-id)
        
        (ok pass-id)
    )
)

;; Use an atomic pass (marks it as used)
(define-public (use-pass (pass-id uint))
    (let ((pass-data (unwrap! (map-get? passes { pass-id: pass-id }) err-pass-not-found)))
        (asserts! (var-get contract-enabled) err-not-authorized)
        (asserts! (is-eq tx-sender (get owner pass-data)) err-not-authorized)
        (asserts! (not (get is-used pass-data)) err-pass-already-used)
        (asserts! (< burn-block-height (get expires-at pass-data)) err-pass-expired)
        
        (ok (map-set passes
            { pass-id: pass-id }
            (merge pass-data { is-used: true })
        ))
    )
)

;; Transfer pass ownership
(define-public (transfer-pass (pass-id uint) (new-owner principal))
    (let ((pass-data (unwrap! (map-get? passes { pass-id: pass-id }) err-pass-not-found)))
        (asserts! (var-get contract-enabled) err-not-authorized)
        (asserts! (is-eq tx-sender (get owner pass-data)) err-not-authorized)
        (asserts! (not (get is-used pass-data)) err-pass-already-used)
        (asserts! (< burn-block-height (get expires-at pass-data)) err-pass-expired)
        
        ;; Update pass ownership
        (map-set passes
            { pass-id: pass-id }
            (merge pass-data { owner: new-owner })
        )
        
        ;; Add to new owner's pass list
        (add-pass-to-user new-owner pass-id)
        
        (ok true)
    )
)

;; Admin function to authorize operators
(define-public (authorize-operator (operator principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (map-set authorized-operators
            { operator: operator }
            { authorized: true }
        ))
    )
)

;; Admin function to revoke operator authorization
(define-public (revoke-operator (operator principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (map-set authorized-operators
            { operator: operator }
            { authorized: false }
        ))
    )
)

;; Admin function to toggle contract state
(define-public (toggle-contract (enabled bool))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (var-set contract-enabled enabled))
    )
)

;; Admin function to update base fee
(define-public (update-base-fee (new-fee uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (var-set base-pass-fee new-fee))
    )
)

;; Admin function to update pass type
(define-public (update-pass-type (type-name (string-ascii 64)) (fee uint) (duration uint) (active bool))
    (begin
        (asserts! (can-manage-contract) err-not-authorized)
        (asserts! (> duration u0) err-invalid-duration)
        (ok (map-set pass-types
            { type-name: type-name }
            {
                fee: fee,
                duration: duration,
                active: active
            }
        ))
    )
)

;; Emergency function to invalidate a pass (admin only)
(define-public (invalidate-pass (pass-id uint))
    (let ((pass-data (unwrap! (map-get? passes { pass-id: pass-id }) err-pass-not-found)))
        (asserts! (can-manage-contract) err-not-authorized)
        (ok (map-set passes
            { pass-id: pass-id }
            (merge pass-data { is-used: true })
        ))
    )
)