;; Sigil Smart Contract
;; A multi-signature system for magical guild requiring elder consensus for rituals

;; Constants
(define-constant archmage tx-sender)
(define-constant err-archmage-only (err u100))
(define-constant err-not-elder (err u101))
(define-constant err-invalid-harmony (err u102))
(define-constant err-already-blessed (err u103))
(define-constant err-invalid-ritual (err u104))
(define-constant err-insufficient-blessings (err u105))
(define-constant err-ritual-faded (err u106))
(define-constant err-ritual-completed (err u107))
(define-constant err-elder-exists (err u108))
(define-constant err-elder-not-found (err u109))

;; Data Variables
(define-data-var harmony-threshold uint u3)
(define-data-var ritual-counter uint u0)
(define-data-var ritual-duration-moons uint u1440) ;; ~24 hours at 1 minute blocks

;; Data Maps
(define-map elder-circle principal bool)
(define-map elder-wisdom principal uint)
(define-map rituals
    uint
    {
        invoker: principal,
        incantation: (string-ascii 50),
        blessed-one: (optional principal),
        mana-cost: (optional uint),
        summoned-at: uint,
        completed: bool,
        blessing-count: uint
    }
)
(define-map elder-blessings { ritual-id: uint, elder: principal } bool)

;; Read-only functions
(define-read-only (get-harmony-threshold)
    (var-get harmony-threshold)
)

(define-read-only (is-elder (mage principal))
    (default-to false (map-get? elder-circle mage))
)

(define-read-only (get-elder-wisdom (elder principal))
    (default-to u0 (map-get? elder-wisdom elder))
)

(define-read-only (get-ritual (ritual-id uint))
    (map-get? rituals ritual-id)
)

(define-read-only (has-blessed (ritual-id uint) (elder principal))
    (default-to false (map-get? elder-blessings { ritual-id: ritual-id, elder: elder }))
)

(define-read-only (get-active-rituals)
    (var-get ritual-counter)
)

(define-read-only (is-ritual-faded (ritual-id uint))
    (match (get-ritual ritual-id)
        ritual-data
        (> stacks-block-height (+ (get summoned-at ritual-data) (var-get ritual-duration-moons)))
        true
    )
)

;; Private functions
(define-private (increment-ritual-counter)
    (let ((current-count (var-get ritual-counter)))
        (var-set ritual-counter (+ current-count u1))
        (+ current-count u1)
    )
)

;; Public functions

;; Initiate new elder into circle
(define-public (initiate-elder (new-elder principal))
    (begin
        (asserts! (is-eq tx-sender archmage) err-archmage-only)
        (asserts! (not (is-elder new-elder)) err-elder-exists)
        (map-set elder-circle new-elder true)
        (map-set elder-wisdom new-elder u0)
        (ok true)
    )
)

;; Banish elder from circle
(define-public (banish-elder (elder-to-banish principal))
    (begin
        (asserts! (is-eq tx-sender archmage) err-archmage-only)
        (asserts! (is-elder elder-to-banish) err-elder-not-found)
        (map-delete elder-circle elder-to-banish)
        (map-delete elder-wisdom elder-to-banish)
        (ok true)
    )
)

;; Set harmony threshold
(define-public (set-harmony-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender archmage) err-archmage-only)
        (asserts! (> new-threshold u0) err-invalid-harmony)
        (var-set harmony-threshold new-threshold)
        (ok true)
    )
)

;; Invoke new ritual
(define-public (invoke-ritual (incantation (string-ascii 50)) (blessed-one (optional principal)) (mana-cost (optional uint)))
    (let ((ritual-id (increment-ritual-counter)))
        (asserts! (is-elder tx-sender) err-not-elder)
        (map-set rituals ritual-id {
            invoker: tx-sender,
            incantation: incantation,
            blessed-one: blessed-one,
            mana-cost: mana-cost,
            summoned-at: stacks-block-height,
            completed: false,
            blessing-count: u1
        })
        (map-set elder-blessings { ritual-id: ritual-id, elder: tx-sender } true)
        (map-set elder-wisdom tx-sender (+ (get-elder-wisdom tx-sender) u1))
        (ok ritual-id)
    )
)

;; Bless ritual
(define-public (bless-ritual (ritual-id uint))
    (let (
        (ritual-data (unwrap! (get-ritual ritual-id) err-invalid-ritual))
        (current-blessings (get blessing-count ritual-data))
    )
        (asserts! (is-elder tx-sender) err-not-elder)
        (asserts! (not (get completed ritual-data)) err-ritual-completed)
        (asserts! (not (is-ritual-faded ritual-id)) err-ritual-faded)
        (asserts! (not (has-blessed ritual-id tx-sender)) err-already-blessed)
        
        (map-set elder-blessings { ritual-id: ritual-id, elder: tx-sender } true)
        (map-set rituals ritual-id (merge ritual-data { blessing-count: (+ current-blessings u1) }))
        (map-set elder-wisdom tx-sender (+ (get-elder-wisdom tx-sender) u1))
        (ok true)
    )
)

;; Complete ritual if harmony achieved
(define-public (complete-ritual (ritual-id uint))
    (let (
        (ritual-data (unwrap! (get-ritual ritual-id) err-invalid-ritual))
        (blessing-count (get blessing-count ritual-data))
        (threshold (var-get harmony-threshold))
    )
        (asserts! (is-elder tx-sender) err-not-elder)
        (asserts! (not (get completed ritual-data)) err-ritual-completed)
        (asserts! (not (is-ritual-faded ritual-id)) err-ritual-faded)
        (asserts! (>= blessing-count threshold) err-insufficient-blessings)
        
        (map-set rituals ritual-id (merge ritual-data { completed: true }))
        (ok true)
    )
)

;; Channel mana transfer if ritual approved
(define-public (channel-mana-transfer (ritual-id uint))
    (let (
        (ritual-data (unwrap! (get-ritual ritual-id) err-invalid-ritual))
        (blessing-count (get blessing-count ritual-data))
        (threshold (var-get harmony-threshold))
        (mana-recipient (unwrap! (get blessed-one ritual-data) err-invalid-ritual))
        (mana-amount (unwrap! (get mana-cost ritual-data) err-invalid-ritual))
    )
        (asserts! (is-elder tx-sender) err-not-elder)
        (asserts! (not (get completed ritual-data)) err-ritual-completed)
        (asserts! (not (is-ritual-faded ritual-id)) err-ritual-faded)
        (asserts! (>= blessing-count threshold) err-insufficient-blessings)
        (asserts! (is-eq (get incantation ritual-data) "transfer") err-invalid-ritual)
        
        (try! (stx-transfer? mana-amount (as-contract tx-sender) mana-recipient))
        (map-set rituals ritual-id (merge ritual-data { completed: true }))
        (ok true)
    )
)

;; Emergency seal
(define-public (emergency-seal)
    (begin
        (asserts! (is-eq tx-sender archmage) err-archmage-only)
        (ok true)
    )
)