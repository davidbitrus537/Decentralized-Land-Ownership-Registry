(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_DISPUTE_NOT_FOUND (err u401))
(define-constant ERR_DISPUTE_ALREADY_EXISTS (err u402))
(define-constant ERR_DISPUTE_CLOSED (err u403))
(define-constant ERR_INVALID_EVIDENCE (err u404))
(define-constant ERR_CANNOT_VOTE_OWN_DISPUTE (err u405))
(define-constant ERR_ALREADY_VOTED (err u406))
(define-constant ERR_INSUFFICIENT_VOTES (err u407))

(define-data-var dispute-fee uint u2000000)
(define-data-var min-votes-required uint u3)
(define-data-var dispute-duration uint u1008)

(define-map disputes
  { dispute-id: uint }
  {
    complainant: principal,
    respondent: principal,
    land-id: uint,
    dispute-type: (string-ascii 64),
    description: (string-ascii 512),
    evidence-hash: (string-ascii 128),
    status: (string-ascii 16),
    created-block: uint,
    resolved-block: uint,
    resolution: (string-ascii 256)
  }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  {
    vote: (string-ascii 16),
    vote-block: uint,
    reasoning: (string-ascii 256)
  }
)

(define-map dispute-vote-count
  { dispute-id: uint }
  {
    favor-complainant: uint,
    favor-respondent: uint,
    total-votes: uint
  }
)

(define-data-var next-dispute-id uint u1)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-dispute-vote (dispute-id uint) (voter principal))
  (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })
)

(define-read-only (get-vote-count (dispute-id uint))
  (default-to 
    { favor-complainant: u0, favor-respondent: u0, total-votes: u0 }
    (map-get? dispute-vote-count { dispute-id: dispute-id })
  )
)

(define-read-only (get-dispute-fee)
  (var-get dispute-fee)
)

(define-public (file-dispute 
  (respondent principal)
  (land-id uint)
  (dispute-type (string-ascii 64))
  (description (string-ascii 512))
  (evidence-hash (string-ascii 128))
)
  (let ((dispute-id (var-get next-dispute-id)))
    (asserts! (> (len evidence-hash) u0) ERR_INVALID_EVIDENCE)
    (try! (stx-transfer? (var-get dispute-fee) tx-sender (as-contract tx-sender)))
    (map-set disputes
      { dispute-id: dispute-id }
      {
        complainant: tx-sender,
        respondent: respondent,
        land-id: land-id,
        dispute-type: dispute-type,
        description: description,
        evidence-hash: evidence-hash,
        status: "open",
        created-block: stacks-block-height,
        resolved-block: u0,
        resolution: ""
      }
    )
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (vote (string-ascii 16)) (reasoning (string-ascii 256)))
  (let (
    (dispute-info (unwrap! (get-dispute dispute-id) ERR_DISPUTE_NOT_FOUND))
    (vote-counts (get-vote-count dispute-id))
  )
    (asserts! (is-eq (get status dispute-info) "open") ERR_DISPUTE_CLOSED)
    (asserts! (not (is-eq tx-sender (get complainant dispute-info))) ERR_CANNOT_VOTE_OWN_DISPUTE)
    (asserts! (not (is-eq tx-sender (get respondent dispute-info))) ERR_CANNOT_VOTE_OWN_DISPUTE)
    (asserts! (is-none (get-dispute-vote dispute-id tx-sender)) ERR_ALREADY_VOTED)
    (asserts! (< stacks-block-height (+ (get created-block dispute-info) (var-get dispute-duration))) ERR_DISPUTE_CLOSED)
    (map-set dispute-votes
      { dispute-id: dispute-id, voter: tx-sender }
      {
        vote: vote,
        vote-block: stacks-block-height,
        reasoning: reasoning
      }
    )
    (if (is-eq vote "complainant")
      (map-set dispute-vote-count
        { dispute-id: dispute-id }
        {
          favor-complainant: (+ (get favor-complainant vote-counts) u1),
          favor-respondent: (get favor-respondent vote-counts),
          total-votes: (+ (get total-votes vote-counts) u1)
        }
      )
      (map-set dispute-vote-count
        { dispute-id: dispute-id }
        {
          favor-complainant: (get favor-complainant vote-counts),
          favor-respondent: (+ (get favor-respondent vote-counts) u1),
          total-votes: (+ (get total-votes vote-counts) u1)
        }
      )
    )
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint))
  (let (
    (dispute-info (unwrap! (get-dispute dispute-id) ERR_DISPUTE_NOT_FOUND))
    (vote-counts (get-vote-count dispute-id))
  )
    (asserts! (is-eq (get status dispute-info) "open") ERR_DISPUTE_CLOSED)
    (asserts! (>= (get total-votes vote-counts) (var-get min-votes-required)) ERR_INSUFFICIENT_VOTES)
    (let (
      (resolution (if (> (get favor-complainant vote-counts) (get favor-respondent vote-counts))
        "complainant-wins"
        "respondent-wins"
      ))
    )
      (map-set disputes
        { dispute-id: dispute-id }
        (merge dispute-info {
          status: "resolved",
          resolved-block: stacks-block-height,
          resolution: resolution
        })
      )
      (ok resolution)
    )
  )
)