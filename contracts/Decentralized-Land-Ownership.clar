(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_LAND_NOT_FOUND (err u101))
(define-constant ERR_LAND_ALREADY_EXISTS (err u102))
(define-constant ERR_NOT_OWNER (err u103))
(define-constant ERR_INVALID_COORDINATES (err u104))
(define-constant ERR_INVALID_SIZE (err u105))
(define-constant ERR_TRANSFER_TO_SELF (err u106))
(define-constant ERR_PENDING_TRANSFER_EXISTS (err u107))
(define-constant ERR_NO_PENDING_TRANSFER (err u108))
(define-constant ERR_INVALID_TRANSFER (err u109))
(define-constant ERR_INVALID_PRICE (err u110))
(define-constant ERR_PRICE_HISTORY_FULL (err u111))

(define-map land-registry
  { land-id: uint }
  {
    owner: principal,
    latitude: int,
    longitude: int,
    size-hectares: uint,
    description: (string-ascii 256),
    registration-block: uint,
    last-transfer-block: uint
  }
)

(define-map land-transfers
  { land-id: uint }
  {
    from: principal,
    to: principal,
    proposed-block: uint,
    expires-block: uint
  }
)

(define-map owner-lands
  { owner: principal }
  { land-ids: (list 100 uint) }
)

(define-data-var next-land-id uint u1)
(define-data-var registry-fee uint u1000000)
(define-data-var transfer-fee uint u500000)

(define-read-only (get-land-info (land-id uint))
  (map-get? land-registry { land-id: land-id })
)

(define-read-only (get-owner-lands (owner principal))
  (default-to 
    { land-ids: (list) }
    (map-get? owner-lands { owner: owner })
  )
)

(define-read-only (get-pending-transfer (land-id uint))
  (map-get? land-transfers { land-id: land-id })
)

(define-read-only (get-registry-fee)
  (var-get registry-fee)
)

(define-read-only (get-transfer-fee)
  (var-get transfer-fee)
)

(define-read-only (get-next-land-id)
  (var-get next-land-id)
)

(define-private (is-valid-coordinates (lat int) (lng int))
  (and 
    (>= lat -90000000)
    (<= lat 90000000)
    (>= lng -180000000)
    (<= lng 180000000)
  )
)

(define-private (add-land-to-owner (owner principal) (land-id uint))
  (let ((current-lands (get land-ids (get-owner-lands owner))))
    (map-set owner-lands
      { owner: owner }
      { land-ids: (unwrap-panic (as-max-len? (append current-lands land-id) u100)) }
    )
  )
)

(define-private (filter-land-from-list (land-list (list 100 uint)) (target-id uint))
  (fold filter-land-helper land-list { target: target-id, result: (list) })
)

(define-private (filter-land-helper (id uint) (acc { target: uint, result: (list 100 uint) }))
  (if (is-eq id (get target acc))
    acc
    (merge acc { result: (unwrap-panic (as-max-len? (append (get result acc) id) u100)) })
  )
)

(define-private (remove-land-from-owner (owner principal) (land-id uint))
  (let ((current-lands (get land-ids (get-owner-lands owner))))
    (map-set owner-lands
      { owner: owner }
      { land-ids: (get result (filter-land-from-list current-lands land-id)) }
    )
  )
)

(define-public (register-land 
  (latitude int) 
  (longitude int) 
  (size-hectares uint) 
  (description (string-ascii 256))
)
  (let ((land-id (var-get next-land-id)))
    (asserts! (is-valid-coordinates latitude longitude) ERR_INVALID_COORDINATES)
    (asserts! (> size-hectares u0) ERR_INVALID_SIZE)
    (try! (stx-transfer? (var-get registry-fee) tx-sender CONTRACT_OWNER))
    (map-set land-registry
      { land-id: land-id }
      {
        owner: tx-sender,
        latitude: latitude,
        longitude: longitude,
        size-hectares: size-hectares,
        description: description,
        registration-block: stacks-block-height,
        last-transfer-block: stacks-block-height
      }
    )
    (add-land-to-owner tx-sender land-id)
    (var-set next-land-id (+ land-id u1))
    (ok land-id)
  )
)

(define-public (propose-transfer (land-id uint) (new-owner principal))
  (let ((land-info (unwrap! (get-land-info land-id) ERR_LAND_NOT_FOUND)))
    (asserts! (is-eq (get owner land-info) tx-sender) ERR_NOT_OWNER)
    (asserts! (not (is-eq tx-sender new-owner)) ERR_TRANSFER_TO_SELF)
    (asserts! (is-none (get-pending-transfer land-id)) ERR_PENDING_TRANSFER_EXISTS)
    (map-set land-transfers
      { land-id: land-id }
      {
        from: tx-sender,
        to: new-owner,
        proposed-block: stacks-block-height,
        expires-block: (+ stacks-block-height u144)
      }
    )
    (ok true)
  )
)

(define-public (accept-transfer (land-id uint))
  (let (
    (transfer-info (unwrap! (get-pending-transfer land-id) ERR_NO_PENDING_TRANSFER))
    (land-info (unwrap! (get-land-info land-id) ERR_LAND_NOT_FOUND))
  )
    (asserts! (is-eq (get to transfer-info) tx-sender) ERR_INVALID_TRANSFER)
    (asserts! (< stacks-block-height (get expires-block transfer-info)) ERR_INVALID_TRANSFER)
    (try! (stx-transfer? (var-get transfer-fee) tx-sender CONTRACT_OWNER))
    (map-set land-registry
      { land-id: land-id }
      (merge land-info {
        owner: tx-sender,
        last-transfer-block: stacks-block-height
      })
    )
    (remove-land-from-owner (get from transfer-info) land-id)
    (add-land-to-owner tx-sender land-id)
    (map-delete land-transfers { land-id: land-id })
    (ok true)
  )
)

(define-public (cancel-transfer (land-id uint))
  (let ((transfer-info (unwrap! (get-pending-transfer land-id) ERR_NO_PENDING_TRANSFER)))
    (asserts! (is-eq (get from transfer-info) tx-sender) ERR_UNAUTHORIZED)
    (map-delete land-transfers { land-id: land-id })
    (ok true)
  )
)

(define-public (update-land-description (land-id uint) (new-description (string-ascii 256)))
  (let ((land-info (unwrap! (get-land-info land-id) ERR_LAND_NOT_FOUND)))
    (asserts! (is-eq (get owner land-info) tx-sender) ERR_NOT_OWNER)
    (map-set land-registry
      { land-id: land-id }
      (merge land-info { description: new-description })
    )
    (ok true)
  )
)

(define-public (set-registry-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set registry-fee new-fee)
    (ok true)
  )
)

(define-public (set-transfer-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set transfer-fee new-fee)
    (ok true)
  )
)

(define-public (emergency-cleanup-expired-transfers (land-id uint))
  (let ((transfer-info (unwrap! (get-pending-transfer land-id) ERR_NO_PENDING_TRANSFER)))
    (asserts! (>= stacks-block-height (get expires-block transfer-info)) ERR_INVALID_TRANSFER)
    (map-delete land-transfers { land-id: land-id })
    (ok true)
  )
)


(define-map land-valuations
  { land-id: uint }
  { 
    current-value: uint,
    last-sale-price: uint,
    last-sale-block: uint,
    appraisal-block: uint
  }
)

(define-map price-history
  { land-id: uint, sale-index: uint }
  {
    price: uint,
    block: uint,
    buyer: principal,
    seller: principal
  }
)

(define-map land-sale-count
  { land-id: uint }
  { count: uint }
)

(define-read-only (get-land-valuation (land-id uint))
  (map-get? land-valuations { land-id: land-id })
)

(define-read-only (get-price-history (land-id uint) (sale-index uint))
  (map-get? price-history { land-id: land-id, sale-index: sale-index })
)

(define-read-only (get-sale-count (land-id uint))
  (default-to { count: u0 } (map-get? land-sale-count { land-id: land-id }))
)

(define-read-only (get-latest-sale-price (land-id uint))
  (let ((sale-count (get count (get-sale-count land-id))))
    (if (is-eq sale-count u0)
      (ok u0)
      (match (get-price-history land-id (- sale-count u1))
        history (ok (get price history))
        (ok u0)
      )
    )
  )
)

(define-public (record-sale-price (land-id uint) (sale-price uint))
  (let (
    (land-info (unwrap! (get-land-info land-id) ERR_LAND_NOT_FOUND))
    (sale-count (get count (get-sale-count land-id)))
  )
    (asserts! (is-eq (get owner land-info) tx-sender) ERR_NOT_OWNER)
    (asserts! (> sale-price u0) ERR_INVALID_PRICE)
    (asserts! (< sale-count u10) ERR_PRICE_HISTORY_FULL)
    (map-set price-history
      { land-id: land-id, sale-index: sale-count }
      {
        price: sale-price,
        block: stacks-block-height,
        buyer: tx-sender,
        seller: tx-sender
      }
    )
    (map-set land-sale-count
      { land-id: land-id }
      { count: (+ sale-count u1) }
    )
    (map-set land-valuations
      { land-id: land-id }
      {
        current-value: sale-price,
        last-sale-price: sale-price,
        last-sale-block: stacks-block-height,
        appraisal-block: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (update-land-valuation (land-id uint) (new-value uint))
  (let ((land-info (unwrap! (get-land-info land-id) ERR_LAND_NOT_FOUND)))
    (asserts! (is-eq (get owner land-info) tx-sender) ERR_NOT_OWNER)
    (asserts! (> new-value u0) ERR_INVALID_PRICE)
    (map-set land-valuations
      { land-id: land-id }
      (merge 
        (default-to 
          { current-value: new-value, last-sale-price: u0, last-sale-block: u0, appraisal-block: stacks-block-height }
          (get-land-valuation land-id)
        )
        { current-value: new-value, appraisal-block: stacks-block-height }
      )
    )
    (ok true)
  )
)
