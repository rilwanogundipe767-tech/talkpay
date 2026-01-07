;; TalkPay - On-Chain Therapy Payment System
;; A decentralized platform for direct therapy session payments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-already-paid (err u107))
(define-constant err-session-not-paid (err u108))
(define-constant err-already-completed (err u109))
(define-constant err-not-available (err u110))
(define-constant err-invalid-duration (err u111))

;; Data Variables
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var total-sessions-created uint u0)
(define-data-var total-payments-processed uint u0)
(define-data-var platform-balance uint u0)

;; Data Maps

;; Therapist profile: stores therapist information
(define-map therapists
    principal
    {
        hourly-rate: uint,
        is-available: bool,
        total-sessions: uint,
        total-earnings: uint,
        registration-block: uint
    }
)

;; Session details: stores information about therapy sessions
(define-map sessions
    uint
    {
        therapist: principal,
        client: principal,
        session-date: uint,
        duration-minutes: uint,
        amount: uint,
        status: (string-ascii 20),
        paid: bool,
        completed: bool,
        therapist-confirmed: bool,
        client-confirmed: bool,
        created-at: uint
    }
)

;; Client payment history
(define-map client-history
    { client: principal, session-id: uint }
    {
        amount-paid: uint,
        payment-block: uint,
        refunded: bool
    }
)

;; Session escrow: holds funds until session completion
(define-map session-escrow
    uint
    { amount: uint, locked: bool }
)

;; Read-only functions

(define-read-only (get-therapist (therapist principal))
    (map-get? therapists therapist)
)

(define-read-only (get-session (session-id uint))
    (map-get? sessions session-id)
)

(define-read-only (get-client-payment (client principal) (session-id uint))
    (map-get? client-history { client: client, session-id: session-id })
)

(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

(define-read-only (get-total-sessions)
    (var-get total-sessions-created)
)

(define-read-only (get-total-payments)
    (var-get total-payments-processed)
)

(define-read-only (get-platform-balance)
    (var-get platform-balance)
)

(define-read-only (is-therapist-registered (therapist principal))
    (is-some (map-get? therapists therapist))
)

(define-read-only (calculate-session-cost (hourly-rate uint) (duration-minutes uint))
    (/ (* hourly-rate duration-minutes) u60)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-read-only (get-session-escrow (session-id uint))
    (map-get? session-escrow session-id)
)

;; Public functions

;; Register as a therapist
(define-public (register-therapist (hourly-rate uint))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (> hourly-rate u0) err-invalid-amount)
        (asserts! (is-none (map-get? therapists caller)) err-already-exists)
        (ok (map-set therapists caller
            {
                hourly-rate: hourly-rate,
                is-available: true,
                total-sessions: u0,
                total-earnings: u0,
                registration-block: stacks-block-height
            }
        ))
    )
)

;; Update therapist availability
(define-public (update-availability (available bool))
    (let
        (
            (caller tx-sender)
            (therapist-data (unwrap! (map-get? therapists caller) err-not-found))
        )
        (ok (map-set therapists caller
            (merge therapist-data { is-available: available })
        ))
    )
)

;; Update therapist hourly rate
(define-public (update-hourly-rate (new-rate uint))
    (let
        (
            (caller tx-sender)
            (therapist-data (unwrap! (map-get? therapists caller) err-not-found))
        )
        (asserts! (> new-rate u0) err-invalid-amount)
        (ok (map-set therapists caller
            (merge therapist-data { hourly-rate: new-rate })
        ))
    )
)

;; Create a therapy session
(define-public (create-session (client principal) (session-date uint) (duration-minutes uint))
    (let
        (
            (therapist tx-sender)
            (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
            (session-id (+ (var-get total-sessions-created) u1))
            (session-cost (calculate-session-cost (get hourly-rate therapist-data) duration-minutes))
        )
        (asserts! (get is-available therapist-data) err-not-available)
        (asserts! (> duration-minutes u0) err-invalid-duration)
        (asserts! (> session-cost u0) err-invalid-amount)
        
        (map-set sessions session-id
            {
                therapist: therapist,
                client: client,
                session-date: session-date,
                duration-minutes: duration-minutes,
                amount: session-cost,
                status: "pending",
                paid: false,
                completed: false,
                therapist-confirmed: false,
                client-confirmed: false,
                created-at: stacks-block-height
            }
        )
        
        (map-set session-escrow session-id
            { amount: u0, locked: false }
        )
        
        (var-set total-sessions-created session-id)
        (map-set therapists therapist
            (merge therapist-data { total-sessions: (+ (get total-sessions therapist-data) u1) })
        )
        (ok session-id)
    )
)

;; Client pays for a session
(define-public (pay-for-session (session-id uint))
    (let
        (
            (caller tx-sender)
            (session-data (unwrap! (map-get? sessions session-id) err-not-found))
            (amount (get amount session-data))
        )
        (asserts! (is-eq caller (get client session-data)) err-unauthorized)
        (asserts! (not (get paid session-data)) err-already-paid)
        (asserts! (> amount u0) err-invalid-amount)
        
        ;; Transfer funds to contract escrow
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        
        ;; Update session status
        (map-set sessions session-id
            (merge session-data { paid: true, status: "paid" })
        )
        
        ;; Lock funds in escrow
        (map-set session-escrow session-id
            { amount: amount, locked: true }
        )
        
        ;; Record payment history
        (map-set client-history { client: caller, session-id: session-id }
            {
                amount-paid: amount,
                payment-block: stacks-block-height,
                refunded: false
            }
        )
        
        (var-set total-payments-processed (+ (var-get total-payments-processed) u1))
        (ok true)
    )
)

;; Therapist confirms session completion
(define-public (therapist-confirm-session (session-id uint))
    (let
        (
            (caller tx-sender)
            (session-data (unwrap! (map-get? sessions session-id) err-not-found))
        )
        (asserts! (is-eq caller (get therapist session-data)) err-unauthorized)
        (asserts! (get paid session-data) err-session-not-paid)
        (asserts! (not (get completed session-data)) err-already-completed)
        
        (ok (map-set sessions session-id
            (merge session-data { therapist-confirmed: true })
        ))
    )
)

;; Client confirms session completion
(define-public (client-confirm-session (session-id uint))
    (let
        (
            (caller tx-sender)
            (session-data (unwrap! (map-get? sessions session-id) err-not-found))
        )
        (asserts! (is-eq caller (get client session-data)) err-unauthorized)
        (asserts! (get paid session-data) err-session-not-paid)
        (asserts! (not (get completed session-data)) err-already-completed)
        
        (ok (map-set sessions session-id
            (merge session-data { client-confirmed: true })
        ))
    )
)

;; Complete session and release funds
(define-public (complete-session (session-id uint))
    (let
        (
            (session-data (unwrap! (map-get? sessions session-id) err-not-found))
            (escrow-data (unwrap! (map-get? session-escrow session-id) err-not-found))
            (amount (get amount escrow-data))
            (platform-fee (calculate-platform-fee amount))
            (therapist-payment (- amount platform-fee))
            (therapist (get therapist session-data))
            (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
        )
        (asserts! (get paid session-data) err-session-not-paid)
        (asserts! (get therapist-confirmed session-data) err-invalid-status)
        (asserts! (get client-confirmed session-data) err-invalid-status)
        (asserts! (not (get completed session-data)) err-already-completed)
        (asserts! (get locked escrow-data) err-invalid-status)
        
        ;; Transfer payment to therapist
        (try! (as-contract (stx-transfer? therapist-payment tx-sender therapist)))
        
        ;; Update platform balance
        (var-set platform-balance (+ (var-get platform-balance) platform-fee))
        
        ;; Update session status
        (map-set sessions session-id
            (merge session-data { completed: true, status: "completed" })
        )
        
        ;; Unlock escrow
        (map-set session-escrow session-id
            { amount: u0, locked: false }
        )
        
        ;; Update therapist earnings
        (map-set therapists therapist
            (merge therapist-data { total-earnings: (+ (get total-earnings therapist-data) therapist-payment) })
        )
        
        (ok true)
    )
)

;; Issue refund for cancelled session
(define-public (refund-session (session-id uint))
    (let
        (
            (caller tx-sender)
            (session-data (unwrap! (map-get? sessions session-id) err-not-found))
            (escrow-data (unwrap! (map-get? session-escrow session-id) err-not-found))
            (amount (get amount escrow-data))
            (client (get client session-data))
            (payment-history (unwrap! (map-get? client-history { client: client, session-id: session-id }) err-not-found))
        )
        (asserts! (is-eq caller (get therapist session-data)) err-unauthorized)
        (asserts! (get paid session-data) err-session-not-paid)
        (asserts! (not (get completed session-data)) err-already-completed)
        (asserts! (get locked escrow-data) err-invalid-status)
        (asserts! (not (get refunded payment-history)) err-already-completed)
        
        ;; Transfer refund to client
        (try! (as-contract (stx-transfer? amount tx-sender client)))
        
        ;; Update session status
        (map-set sessions session-id
            (merge session-data { status: "refunded" })
        )
        
        ;; Unlock escrow
        (map-set session-escrow session-id
            { amount: u0, locked: false }
        )
        
        ;; Mark as refunded
        (map-set client-history { client: client, session-id: session-id }
            (merge payment-history { refunded: true })
        )
        
        (ok true)
    )
)

;; Administrative function: update platform fee
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u20) err-invalid-amount) ;; Max 20% fee
        (ok (var-set platform-fee-percentage new-fee))
    )
)

;; Administrative function: withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
    (let
        (
            (balance (var-get platform-balance))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= amount balance) err-insufficient-funds)
        
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        (var-set platform-balance (- balance amount))
        (ok true)
    )
)

;; Emergency function: pause therapist
(define-public (emergency-pause-therapist (therapist principal))
    (let
        (
            (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set therapists therapist
            (merge therapist-data { is-available: false })
        ))
    )
)

;; title: talkpay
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

