;; Grain Exchange Market Contract
;; Decentralized platform for farmers and traders to exchange grain with STX settlement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-quantity (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-listing-inactive (err u106))
(define-constant err-already-exists (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-invalid-rating (err u109))
(define-constant err-order-not-complete (err u110))
(define-constant err-already-confirmed (err u111))
(define-constant err-invalid-grain-type (err u112))
(define-constant err-invalid-quality (err u113))

(define-constant platform-fee-percent u2)
(define-constant min-order-quantity u10)
(define-constant max-listing-quantity u10000)

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var order-nonce uint u0)
(define-data-var total-platform-fees uint u0)

;; Data Maps

;; User profiles tracking farmers and traders
(define-map user-profiles
  principal
  {
    registered: bool,
    total-listings: uint,
    total-orders: uint,
    completed-sales: uint,
    completed-purchases: uint,
    reputation-score: uint,
    total-ratings: uint
  }
)

;; Grain listings from farmers
(define-map grain-listings
  uint
  {
    seller: principal,
    grain-type: (string-ascii 20),
    quantity-available: uint,
    price-per-unit: uint,
    quality-grade: (string-ascii 10),
    listing-date: uint,
    active: bool,
    total-sold: uint
  }
)

;; Purchase orders from traders
(define-map orders
  uint
  {
    listing-id: uint,
    buyer: principal,
    seller: principal,
    quantity: uint,
    total-price: uint,
    platform-fee: uint,
    order-date: uint,
    status: (string-ascii 20),
    delivery-confirmed: bool,
    receipt-confirmed: bool,
    rating: (optional uint)
  }
)

;; Escrow balances for pending orders
(define-map escrow-balances
  uint
  uint
)

;; Listing ownership index
(define-map seller-listings
  { seller: principal, listing-id: uint }
  bool
)

;; Buyer orders index
(define-map buyer-orders
  { buyer: principal, order-id: uint }
  bool
)

;; Read-only functions

(define-read-only (get-listing (listing-id uint))
  (map-get? grain-listings listing-id)
)

(define-read-only (get-order (order-id uint))
  (map-get? orders order-id)
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-listing-nonce)
  (var-get listing-nonce)
)

(define-read-only (get-order-nonce)
  (var-get order-nonce)
)

(define-read-only (get-escrow-balance (order-id uint))
  (default-to u0 (map-get? escrow-balances order-id))
)

(define-read-only (get-platform-fees)
  (var-get total-platform-fees)
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

(define-read-only (calculate-total-cost (price-per-unit uint) (quantity uint))
  (let
    (
      (subtotal (* price-per-unit quantity))
      (fee (calculate-platform-fee subtotal))
    )
    { subtotal: subtotal, fee: fee, total: (+ subtotal fee) }
  )
)

(define-read-only (is-listing-owner (listing-id uint) (user principal))
  (match (map-get? grain-listings listing-id)
    listing (is-eq (get seller listing) user)
    false
  )
)

(define-read-only (is-order-buyer (order-id uint) (user principal))
  (match (map-get? orders order-id)
    order (is-eq (get buyer order) user)
    false
  )
)

;; Private functions

(define-private (is-valid-grain-type (grain-type (string-ascii 20)))
  (or
    (is-eq grain-type "wheat")
    (or
      (is-eq grain-type "corn")
      (or
        (is-eq grain-type "rice")
        (or
          (is-eq grain-type "barley")
          (is-eq grain-type "oats")
        )
      )
    )
  )
)

(define-private (is-valid-quality (quality (string-ascii 10)))
  (or
    (is-eq quality "premium")
    (or
      (is-eq quality "standard")
      (is-eq quality "basic")
    )
  )
)

;; Public functions

;; Register a new user profile
(define-public (register-user)
  (let
    (
      (user tx-sender)
      (existing-profile (map-get? user-profiles user))
    )
    (if (is-some existing-profile)
      err-already-exists
      (begin
        (map-set user-profiles user {
          registered: true,
          total-listings: u0,
          total-orders: u0,
          completed-sales: u0,
          completed-purchases: u0,
          reputation-score: u0,
          total-ratings: u0
        })
        (ok true)
      )
    )
  )
)

;; Create a new grain listing
(define-public (create-listing 
  (grain-type (string-ascii 20))
  (quantity uint)
  (price-per-unit uint)
  (quality-grade (string-ascii 10))
  )
  (let
    (
      (listing-id (var-get listing-nonce))
      (seller tx-sender)
      (user-profile (unwrap! (map-get? user-profiles seller) err-not-found))
    )
    (asserts! (is-valid-grain-type grain-type) err-invalid-grain-type)
    (asserts! (is-valid-quality quality-grade) err-invalid-quality)
    (asserts! (and (>= quantity min-order-quantity) (<= quantity max-listing-quantity)) err-invalid-quantity)
    (asserts! (> price-per-unit u0) err-invalid-price)
    
    (map-set grain-listings listing-id {
      seller: seller,
      grain-type: grain-type,
      quantity-available: quantity,
      price-per-unit: price-per-unit,
      quality-grade: quality-grade,
      listing-date: burn-block-height,
      active: true,
      total-sold: u0
    })
    
    (map-set seller-listings { seller: seller, listing-id: listing-id } true)
    
    (map-set user-profiles seller
      (merge user-profile { total-listings: (+ (get total-listings user-profile) u1) })
    )
    
    (var-set listing-nonce (+ listing-id u1))
    (ok listing-id)
  )
)

;; Update listing quantity or price
(define-public (update-listing
  (listing-id uint)
  (new-quantity (optional uint))
  (new-price (optional uint))
  )
  (let
    (
      (listing (unwrap! (map-get? grain-listings listing-id) err-not-found))
    )
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (asserts! (get active listing) err-listing-inactive)
    
    (map-set grain-listings listing-id
      (merge listing {
        quantity-available: (default-to (get quantity-available listing) new-quantity),
        price-per-unit: (default-to (get price-per-unit listing) new-price)
      })
    )
    (ok true)
  )
)

;; Deactivate a listing
(define-public (deactivate-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? grain-listings listing-id) err-not-found))
    )
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (map-set grain-listings listing-id (merge listing { active: false }))
    (ok true)
  )
)

;; Place an order and lock STX in escrow
(define-public (place-order (listing-id uint) (quantity uint))
  (let
    (
      (listing (unwrap! (map-get? grain-listings listing-id) err-not-found))
      (buyer tx-sender)
      (seller (get seller listing))
      (buyer-profile (unwrap! (map-get? user-profiles buyer) err-not-found))
      (order-id (var-get order-nonce))
      (cost-breakdown (calculate-total-cost (get price-per-unit listing) quantity))
      (total-cost (get total cost-breakdown))
      (platform-fee (get fee cost-breakdown))
      (subtotal (get subtotal cost-breakdown))
    )
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (>= (get quantity-available listing) quantity) err-invalid-quantity)
    (asserts! (>= quantity min-order-quantity) err-invalid-quantity)
    (asserts! (not (is-eq buyer seller)) err-unauthorized)
    
    ;; Transfer STX to contract for escrow
    (try! (stx-transfer? total-cost buyer (as-contract tx-sender)))
    
    ;; Create order record
    (map-set orders order-id {
      listing-id: listing-id,
      buyer: buyer,
      seller: seller,
      quantity: quantity,
      total-price: subtotal,
      platform-fee: platform-fee,
      order-date: burn-block-height,
      status: "pending",
      delivery-confirmed: false,
      receipt-confirmed: false,
      rating: none
    })
    
    ;; Store escrow balance
    (map-set escrow-balances order-id total-cost)
    
    ;; Update listing quantity
    (map-set grain-listings listing-id
      (merge listing {
        quantity-available: (- (get quantity-available listing) quantity),
        total-sold: (+ (get total-sold listing) quantity)
      })
    )
    
    ;; Update buyer profile
    (map-set user-profiles buyer
      (merge buyer-profile { total-orders: (+ (get total-orders buyer-profile) u1) })
    )
    
    ;; Index order
    (map-set buyer-orders { buyer: buyer, order-id: order-id } true)
    
    (var-set order-nonce (+ order-id u1))
    (ok order-id)
  )
)

;; Seller confirms delivery
(define-public (confirm-delivery (order-id uint))
  (let
    (
      (order (unwrap! (map-get? orders order-id) err-not-found))
    )
    (asserts! (is-eq (get seller order) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status order) "pending") err-invalid-status)
    (asserts! (not (get delivery-confirmed order)) err-already-confirmed)
    
    (map-set orders order-id
      (merge order {
        delivery-confirmed: true,
        status: "delivered"
      })
    )
    (ok true)
  )
)

;; Buyer confirms receipt and releases payment
(define-public (confirm-receipt (order-id uint))
  (let
    (
      (order (unwrap! (map-get? orders order-id) err-not-found))
      (buyer (get buyer order))
      (seller (get seller order))
      (seller-profile (unwrap! (map-get? user-profiles seller) err-not-found))
      (buyer-profile (unwrap! (map-get? user-profiles buyer) err-not-found))
      (escrow-amount (unwrap! (map-get? escrow-balances order-id) err-not-found))
      (payment-to-seller (get total-price order))
      (platform-fee (get platform-fee order))
    )
    (asserts! (is-eq buyer tx-sender) err-unauthorized)
    (asserts! (get delivery-confirmed order) err-invalid-status)
    (asserts! (not (get receipt-confirmed order)) err-already-confirmed)
    
    ;; Transfer payment to seller
    (try! (as-contract (stx-transfer? payment-to-seller tx-sender seller)))
    
    ;; Keep platform fee in contract
    (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
    
    ;; Update order status
    (map-set orders order-id
      (merge order {
        receipt-confirmed: true,
        status: "completed"
      })
    )
    
    ;; Clear escrow
    (map-delete escrow-balances order-id)
    
    ;; Update profiles
    (map-set user-profiles seller
      (merge seller-profile { completed-sales: (+ (get completed-sales seller-profile) u1) })
    )
    
    (map-set user-profiles buyer
      (merge buyer-profile { completed-purchases: (+ (get completed-purchases buyer-profile) u1) })
    )
    
    (ok true)
  )
)

;; Rate a completed order
(define-public (rate-order (order-id uint) (rating uint))
  (let
    (
      (order (unwrap! (map-get? orders order-id) err-not-found))
      (seller (get seller order))
      (seller-profile (unwrap! (map-get? user-profiles seller) err-not-found))
      (current-score (get reputation-score seller-profile))
      (current-ratings (get total-ratings seller-profile))
      (new-total-ratings (+ current-ratings u1))
      (new-score (/ (+ current-score rating) new-total-ratings))
    )
    (asserts! (is-eq (get buyer order) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status order) "completed") err-order-not-complete)
    (asserts! (is-none (get rating order)) err-already-confirmed)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Update order with rating
    (map-set orders order-id (merge order { rating: (some rating) }))
    
    ;; Update seller reputation
    (map-set user-profiles seller
      (merge seller-profile {
        reputation-score: new-score,
        total-ratings: new-total-ratings
      })
    )
    
    (ok true)
  )
)

;; Cancel order (only if not yet delivered)
(define-public (cancel-order (order-id uint))
  (let
    (
      (order (unwrap! (map-get? orders order-id) err-not-found))
      (buyer (get buyer order))
      (listing-id (get listing-id order))
      (listing (unwrap! (map-get? grain-listings listing-id) err-not-found))
      (escrow-amount (unwrap! (map-get? escrow-balances order-id) err-not-found))
    )
    (asserts! (is-eq buyer tx-sender) err-unauthorized)
    (asserts! (is-eq (get status order) "pending") err-invalid-status)
    (asserts! (not (get delivery-confirmed order)) err-invalid-status)
    
    ;; Refund buyer
    (try! (as-contract (stx-transfer? escrow-amount tx-sender buyer)))
    
    ;; Restore listing quantity
    (map-set grain-listings listing-id
      (merge listing {
        quantity-available: (+ (get quantity-available listing) (get quantity order)),
        total-sold: (- (get total-sold listing) (get quantity order))
      })
    )
    
    ;; Update order status
    (map-set orders order-id (merge order { status: "cancelled" }))
    
    ;; Clear escrow
    (map-delete escrow-balances order-id)
    
    (ok true)
  )
)

;; Withdraw platform fees (owner only)
(define-public (withdraw-fees (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-platform-fees)) err-insufficient-payment)
    
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set total-platform-fees (- (var-get total-platform-fees) amount))
    (ok true)
  )
)

;; title: grain-exchange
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

