(define-constant ERR_UNAUTHORIZED (err u600))
(define-constant ERR_LAND_NOT_FOUND (err u601))
(define-constant ERR_INVALID_CERTIFICATION (err u602))
(define-constant ERR_ALREADY_CERTIFIED (err u603))
(define-constant ERR_CERT_NOT_FOUND (err u604))
(define-constant ERR_VALIDATOR_EXISTS (err u605))
(define-constant ERR_NOT_VALIDATOR (err u606))

(define-data-var registry-owner principal tx-sender)
(define-data-var certification-fee uint u500000)
(define-data-var next-cert-id uint u1)

(define-map authorized-validators
  { validator: principal }
  {
    name: (string-ascii 64),
    specialization: (string-ascii 32),
    authorized-block: uint,
    total-certs-issued: uint,
    active: bool
  }
)

(define-map land-certifications
  { cert-id: uint }
  {
    land-id: uint,
    validator: principal,
    cert-type: (string-ascii 32),
    details: (string-ascii 256),
    issued-block: uint,
    expiry-block: uint,
    revoked: bool
  }
)

(define-map land-cert-index
  { land-id: uint }
  { cert-ids: (list 20 uint) }
)

(define-read-only (is-validator (validator principal))
  (match (map-get? authorized-validators { validator: validator })
    val-info (get active val-info)
    false
  )
)

(define-read-only (get-validator-info (validator principal))
  (map-get? authorized-validators { validator: validator })
)

(define-read-only (get-certification (cert-id uint))
  (map-get? land-certifications { cert-id: cert-id })
)

(define-read-only (get-land-certifications (land-id uint))
  (default-to { cert-ids: (list) } (map-get? land-cert-index { land-id: land-id }))
)

(define-public (authorize-validator (validator principal) (name (string-ascii 64)) (specialization (string-ascii 32)))
  (begin
    (asserts! (is-eq tx-sender (var-get registry-owner)) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? authorized-validators { validator: validator })) ERR_VALIDATOR_EXISTS)
    (map-set authorized-validators
      { validator: validator }
      { name: name, specialization: specialization, authorized-block: stacks-block-height, total-certs-issued: u0, active: true }
    )
    (ok true)
  )
)

(define-public (issue-certification (land-id uint) (cert-type (string-ascii 32)) (details (string-ascii 256)) (validity-blocks uint))
  (let (
    (land-info (unwrap! (contract-call? .Decentralized-Land-Ownership get-land-info land-id) ERR_LAND_NOT_FOUND))
    (validator-info (unwrap! (get-validator-info tx-sender) ERR_NOT_VALIDATOR))
    (cert-id (var-get next-cert-id))
    (current-certs (get cert-ids (get-land-certifications land-id)))
  )
    (asserts! (get active validator-info) ERR_NOT_VALIDATOR)
    (try! (stx-transfer? (var-get certification-fee) (get owner land-info) tx-sender))
    (map-set land-certifications
      { cert-id: cert-id }
      { land-id: land-id, validator: tx-sender, cert-type: cert-type, details: details, issued-block: stacks-block-height, expiry-block: (+ stacks-block-height validity-blocks), revoked: false }
    )
    (map-set land-cert-index
      { land-id: land-id }
      { cert-ids: (unwrap-panic (as-max-len? (append current-certs cert-id) u20)) }
    )
    (map-set authorized-validators
      { validator: tx-sender }
      (merge validator-info { total-certs-issued: (+ (get total-certs-issued validator-info) u1) })
    )
    (var-set next-cert-id (+ cert-id u1))
    (ok cert-id)
  )
)

(define-public (revoke-certification (cert-id uint))
  (let ((cert-info (unwrap! (get-certification cert-id) ERR_CERT_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get validator cert-info)) ERR_UNAUTHORIZED)
    (map-set land-certifications { cert-id: cert-id } (merge cert-info { revoked: true }))
    (ok true)
  )
)
