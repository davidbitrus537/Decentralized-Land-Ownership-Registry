(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_LAND_NOT_FOUND (err u501))
(define-constant ERR_INVALID_TAX_RATE (err u502))
(define-constant ERR_PAYMENT_TOO_LOW (err u503))
(define-constant ERR_NO_TAX_DUE (err u504))
(define-constant ERR_ALREADY_PAID (err u505))

(define-data-var tax-collector principal tx-sender)
(define-data-var base-tax-rate uint u100000)
(define-data-var penalty-rate uint u10)
(define-data-var tax-period-blocks uint u4320)

(define-map land-tax-records
  { land-id: uint }
  {
    total-paid: uint,
    last-payment-block: uint,
    last-payment-amount: uint,
    payment-count: uint,
    penalties-paid: uint
  }
)

(define-map tax-payments
  { land-id: uint, payment-index: uint }
  {
    payer: principal,
    amount: uint,
    block-height: uint,
    period-start: uint,
    period-end: uint
  }
)

(define-data-var total-revenue uint u0)

(define-read-only (get-tax-record (land-id uint))
  (map-get? land-tax-records { land-id: land-id })
)

(define-read-only (get-payment-history (land-id uint) (payment-index uint))
  (map-get? tax-payments { land-id: land-id, payment-index: payment-index })
)

(define-read-only (calculate-tax-due (land-id uint))
  (let ((land-info (unwrap! (contract-call? .Decentralized-Land-Ownership get-land-info land-id) ERR_LAND_NOT_FOUND)))
    (ok (* (get size-hectares land-info) (var-get base-tax-rate)))
  )
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-public (pay-land-tax (land-id uint))
  (let (
    (land-info (unwrap! (contract-call? .Decentralized-Land-Ownership get-land-info land-id) ERR_LAND_NOT_FOUND))
    (tax-due (unwrap-panic (calculate-tax-due land-id)))
    (tax-record (default-to { total-paid: u0, last-payment-block: u0, last-payment-amount: u0, payment-count: u0, penalties-paid: u0 } (get-tax-record land-id)))
    (blocks-since-payment (- stacks-block-height (get last-payment-block tax-record)))
  )
    (asserts! (> tax-due u0) ERR_NO_TAX_DUE)
    (asserts! (> blocks-since-payment (var-get tax-period-blocks)) ERR_ALREADY_PAID)
    (try! (stx-transfer? tax-due tx-sender (as-contract tx-sender)))
    (map-set land-tax-records
      { land-id: land-id }
      {
        total-paid: (+ (get total-paid tax-record) tax-due),
        last-payment-block: stacks-block-height,
        last-payment-amount: tax-due,
        payment-count: (+ (get payment-count tax-record) u1),
        penalties-paid: (get penalties-paid tax-record)
      }
    )
    (map-set tax-payments
      { land-id: land-id, payment-index: (get payment-count tax-record) }
      {
        payer: tx-sender,
        amount: tax-due,
        block-height: stacks-block-height,
        period-start: (get last-payment-block tax-record),
        period-end: stacks-block-height
      }
    )
    (var-set total-revenue (+ (var-get total-revenue) tax-due))
    (ok tax-due)
  )
)

(define-public (set-tax-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get tax-collector)) ERR_UNAUTHORIZED)
    (asserts! (> new-rate u0) ERR_INVALID_TAX_RATE)
    (var-set base-tax-rate new-rate)
    (ok true)
  )
)

(define-public (distribute-revenue (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get tax-collector)) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get total-revenue)) ERR_PAYMENT_TOO_LOW)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set total-revenue (- (var-get total-revenue) amount))
    (ok true)
  )
)