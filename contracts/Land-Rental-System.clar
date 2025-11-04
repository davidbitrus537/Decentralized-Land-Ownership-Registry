(define-constant ERR_LAND_NOT_FOUND (err u300))
(define-constant ERR_NOT_OWNER (err u301))
(define-constant ERR_RENTAL_NOT_AVAILABLE (err u302))
(define-constant ERR_INVALID_DURATION (err u303))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u304))
(define-constant ERR_RENTAL_ACTIVE (err u305))
(define-constant ERR_RENTAL_NOT_FOUND (err u306))
(define-constant ERR_NOT_RENTER (err u307))



(define-map rental-listings
  { land-id: uint }
  {
    owner: principal,
    daily-rate: uint,
    min-duration: uint,
    max-duration: uint,
    available: bool
  }
)

(define-map active-rentals
  { land-id: uint }
  {
    renter: principal,
    owner: principal,
    start-block: uint,
    end-block: uint,
    daily-rate: uint,
    total-paid: uint
  }
)

(define-map rental-history
  { land-id: uint, rental-index: uint }
  {
    renter: principal,
    owner: principal,
    start-block: uint,
    end-block: uint,
    daily-rate: uint,
    total-paid: uint
  }
)

(define-map land-rental-count
  { land-id: uint }
  { count: uint }
)

(define-read-only (get-rental-listing (land-id uint))
  (map-get? rental-listings { land-id: land-id })
)

(define-read-only (get-active-rental (land-id uint))
  (map-get? active-rentals { land-id: land-id })
)

(define-read-only (get-rental-history (land-id uint) (rental-index uint))
  (map-get? rental-history { land-id: land-id, rental-index: rental-index })
)

(define-read-only (get-rental-count (land-id uint))
  (default-to { count: u0 } (map-get? land-rental-count { land-id: land-id }))
)

(define-public (list-for-rent (land-id uint) (daily-rate uint) (min-duration uint) (max-duration uint))
  (let ((land-info (unwrap! (contract-call? .Decentralized-Land-Ownership get-land-info land-id) ERR_LAND_NOT_FOUND)))
    (asserts! (is-eq (get owner land-info) tx-sender) ERR_NOT_OWNER)
    (asserts! (and (> daily-rate u0) (> min-duration u0) (<= min-duration max-duration)) ERR_INVALID_DURATION)
    (asserts! (is-none (get-active-rental land-id)) ERR_RENTAL_ACTIVE)
    (map-set rental-listings
      { land-id: land-id }
      {
        owner: tx-sender,
        daily-rate: daily-rate,
        min-duration: min-duration,
        max-duration: max-duration,
        available: true
      }
    )
    (ok true)
  )
)

(define-public (rent-land (land-id uint) (duration-days uint))
  (let (
    (listing (unwrap! (get-rental-listing land-id) ERR_RENTAL_NOT_AVAILABLE))
    (total-cost (* (get daily-rate listing) duration-days))
  )
    (asserts! (get available listing) ERR_RENTAL_NOT_AVAILABLE)
    (asserts! (and (>= duration-days (get min-duration listing)) (<= duration-days (get max-duration listing))) ERR_INVALID_DURATION)
    (asserts! (is-none (get-active-rental land-id)) ERR_RENTAL_ACTIVE)
    (try! (stx-transfer? total-cost tx-sender (get owner listing)))
    (map-set active-rentals
      { land-id: land-id }
      {
        renter: tx-sender,
        owner: (get owner listing),
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (* duration-days u144)),
        daily-rate: (get daily-rate listing),
        total-paid: total-cost
      }
    )
    (map-set rental-listings
      { land-id: land-id }
      (merge listing { available: false })
    )
    (ok true)
  )
)

(define-public (end-rental (land-id uint))
  (let ((rental (unwrap! (get-active-rental land-id) ERR_RENTAL_NOT_FOUND)))
    (asserts! (>= stacks-block-height (get end-block rental)) ERR_RENTAL_ACTIVE)
    (let ((rental-count (get count (get-rental-count land-id))))
      (map-set rental-history
        { land-id: land-id, rental-index: rental-count }
        {
          renter: (get renter rental),
          owner: (get owner rental),
          start-block: (get start-block rental),
          end-block: (get end-block rental),
          daily-rate: (get daily-rate rental),
          total-paid: (get total-paid rental)
        }
      )
      (map-set land-rental-count
        { land-id: land-id }
        { count: (+ rental-count u1) }
      )
      (map-delete active-rentals { land-id: land-id })
      (match (get-rental-listing land-id)
        listing (map-set rental-listings { land-id: land-id } (merge listing { available: true }))
        true
      )
      (ok true)
    )
  )
)
