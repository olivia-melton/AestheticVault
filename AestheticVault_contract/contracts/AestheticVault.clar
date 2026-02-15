;; title: AestheticVault
;; version: 1.0.0
;; summary: Merit-judged aesthetic competition contract
;; description: Enables creative submissions, anonymous voting, and excellence-based
;; laureate selection with tokenized reward escrow mechanics.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-competition-closed (err u103))
(define-constant err-competition-active (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-cannot-vote-own (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-invalid-submission (err u108))
(define-constant err-voting-not-started (err u109))
(define-constant err-voting-ended (err u110))
(define-constant err-no-winner (err u111))

;; data vars
(define-data-var competition-counter uint u0)

;; data maps
(define-map competitions
  uint
  {
    title: (string-ascii 100),
    description: (string-utf8 500),
    creator: principal,
    prize-pool: uint,
    start-block: uint,
    voting-start-block: uint,
    end-block: uint,
    status: (string-ascii 20), ;; "open", "voting", "closed"
    winner: (optional principal),
    total-submissions: uint
  }
)

(define-map submissions
  { competition-id: uint, submission-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    content-hash: (string-ascii 64), ;; IPFS hash or similar
    description: (string-utf8 500),
    submission-block: uint,
    votes: uint
  }
)

(define-map submission-counter
  uint ;; competition-id
  uint ;; number of submissions
)

(define-map votes
  { competition-id: uint, voter: principal }
  { submission-id: uint, vote-block: uint }
)

(define-map user-votes
  { competition-id: uint, submission-id: uint, voter: principal }
  bool
)

;; private functions
(define-private (get-next-competition-id)
  (let ((current-id (var-get competition-counter)))
    (var-set competition-counter (+ current-id u1))
    current-id
  )
)

(define-private (get-next-submission-id (competition-id uint))
  (let ((current-count (default-to u0 (map-get? submission-counter competition-id))))
    (map-set submission-counter competition-id (+ current-count u1))
    current-count
  )
)

;; public functions

;; Create a new aesthetic competition with prize escrow
(define-public (create-competition
    (title (string-ascii 100))
    (description (string-utf8 500))
    (prize-amount uint)
    (submission-duration uint)
    (voting-duration uint))
  (let
    (
      (competition-id (get-next-competition-id))
      (start-block burn-block-height)
      (voting-start (+ burn-block-height submission-duration))
      (end-block (+ voting-start voting-duration))
    )
    ;; Transfer prize to contract escrow
    (try! (stx-transfer? prize-amount tx-sender (as-contract tx-sender)))

    ;; Create competition record
    (map-set competitions competition-id {
      title: title,
      description: description,
      creator: tx-sender,
      prize-pool: prize-amount,
      start-block: start-block,
      voting-start-block: voting-start,
      end-block: end-block,
      status: "open",
      winner: none,
      total-submissions: u0
    })

    (ok competition-id)
  )
)

;; Submit creative work to competition
(define-public (submit-work
    (competition-id uint)
    (title (string-ascii 100))
    (content-hash (string-ascii 64))
    (description (string-utf8 500)))
  (let
    (
      (competition (unwrap! (map-get? competitions competition-id) err-not-found))
      (submission-id (get-next-submission-id competition-id))
    )
    ;; Verify competition is open for submissions
    (asserts! (is-eq (get status competition) "open") err-competition-closed)
    (asserts! (< burn-block-height (get voting-start-block competition)) err-competition-closed)

    ;; Create submission
    (map-set submissions { competition-id: competition-id, submission-id: submission-id } {
      creator: tx-sender,
      title: title,
      content-hash: content-hash,
      description: description,
      submission-block: burn-block-height,
      votes: u0
    })

    ;; Update competition submission count
    (map-set competitions competition-id
      (merge competition { total-submissions: (+ (get total-submissions competition) u1) })
    )

    (ok submission-id)
  )
)

;; Anonymous voting for submissions
(define-public (vote-for-submission
    (competition-id uint)
    (submission-id uint))
  (let
    (
      (competition (unwrap! (map-get? competitions competition-id) err-not-found))
      (submission (unwrap! (map-get? submissions { competition-id: competition-id, submission-id: submission-id }) err-not-found))
      (existing-vote (map-get? votes { competition-id: competition-id, voter: tx-sender }))
    )
    ;; Verify voting is active
    (asserts! (>= burn-block-height (get voting-start-block competition)) err-voting-not-started)
    (asserts! (< burn-block-height (get end-block competition)) err-voting-ended)

    ;; Ensure voter hasn't already voted in this competition
    (asserts! (is-none existing-vote) err-already-voted)

    ;; Prevent voting for own submission
    (asserts! (not (is-eq tx-sender (get creator submission))) err-cannot-vote-own)

    ;; Record vote
    (map-set votes
      { competition-id: competition-id, voter: tx-sender }
      { submission-id: submission-id, vote-block: burn-block-height }
    )

    (map-set user-votes
      { competition-id: competition-id, submission-id: submission-id, voter: tx-sender }
      true
    )

    ;; Update vote count
    (map-set submissions
      { competition-id: competition-id, submission-id: submission-id }
      (merge submission { votes: (+ (get votes submission) u1) })
    )

    ;; Update competition status to voting if needed
    (if (is-eq (get status competition) "open")
      (map-set competitions competition-id
        (merge competition { status: "voting" })
      )
      true
    )

    (ok true)
  )
)

;; Finalize competition and select laureate (winner)
(define-public (finalize-competition (competition-id uint))
  (let
    (
      (competition (unwrap! (map-get? competitions competition-id) err-not-found))
      (winner-data (try! (determine-winner competition-id (get total-submissions competition))))
    )
    ;; Verify voting period has ended
    (asserts! (>= burn-block-height (get end-block competition)) err-competition-active)
    (asserts! (is-eq (get status competition) "voting") err-competition-closed)

    ;; Update competition with winner
    (map-set competitions competition-id
      (merge competition {
        status: "closed",
        winner: (some (get winner winner-data))
      })
    )

    ;; Transfer prize to winner
    (try! (as-contract (stx-transfer?
      (get prize-pool competition)
      tx-sender
      (get winner winner-data)
    )))

    (ok (get winner winner-data))
  )
)

;; Determine winner by finding submission with most votes
(define-private (determine-winner (competition-id uint) (total-submissions uint))
  (let
    (
      (winner-result (fold check-submission-votes (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
        { competition-id: competition-id, max-votes: u0, winner-id: u0, winner-principal: contract-owner, found: false }
      ))
    )
    (asserts! (get found winner-result) err-no-winner)
    (ok { winner: (get winner-principal winner-result), votes: (get max-votes winner-result) })
  )
)

(define-private (check-submission-votes
    (submission-id uint)
    (state { competition-id: uint, max-votes: uint, winner-id: uint, winner-principal: principal, found: bool }))
  (let
    (
      (submission-opt (map-get? submissions {
        competition-id: (get competition-id state),
        submission-id: submission-id
      }))
    )
    (match submission-opt
      submission
        (if (> (get votes submission) (get max-votes state))
          {
            competition-id: (get competition-id state),
            max-votes: (get votes submission),
            winner-id: submission-id,
            winner-principal: (get creator submission),
            found: true
          }
          state
        )
      state
    )
  )
)

;; Add additional funds to competition prize pool
(define-public (add-to-prize-pool (competition-id uint) (amount uint))
  (let
    (
      (competition (unwrap! (map-get? competitions competition-id) err-not-found))
    )
    (asserts! (not (is-eq (get status competition) "closed")) err-competition-closed)

    ;; Transfer additional funds
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update prize pool
    (map-set competitions competition-id
      (merge competition { prize-pool: (+ (get prize-pool competition) amount) })
    )

    (ok true)
  )
)

;; read-only functions

;; Get competition details
(define-read-only (get-competition (competition-id uint))
  (ok (map-get? competitions competition-id))
)

;; Get submission details
(define-read-only (get-submission (competition-id uint) (submission-id uint))
  (ok (map-get? submissions { competition-id: competition-id, submission-id: submission-id }))
)

;; Get vote for a user in a competition
(define-read-only (get-user-vote (competition-id uint) (voter principal))
  (ok (map-get? votes { competition-id: competition-id, voter: voter }))
)

;; Check if user has voted for specific submission
(define-read-only (has-voted-for-submission
    (competition-id uint)
    (submission-id uint)
    (voter principal))
  (ok (default-to false (map-get? user-votes {
    competition-id: competition-id,
    submission-id: submission-id,
    voter: voter
  })))
)

;; Get competition status
(define-read-only (get-competition-status (competition-id uint))
  (let
    (
      (competition (unwrap! (map-get? competitions competition-id) err-not-found))
    )
    (ok {
      status: (get status competition),
      current-block: burn-block-height,
      voting-start-block: (get voting-start-block competition),
      end-block: (get end-block competition),
      can-submit: (and (is-eq (get status competition) "open")
                      (< burn-block-height (get voting-start-block competition))),
      can-vote: (and (>= burn-block-height (get voting-start-block competition))
                    (< burn-block-height (get end-block competition))),
      can-finalize: (>= burn-block-height (get end-block competition))
    })
  )
)

;; Get total number of competitions
(define-read-only (get-competition-count)
  (ok (var-get competition-counter))
)

;; Get submission count for a competition
(define-read-only (get-submission-count (competition-id uint))
  (ok (default-to u0 (map-get? submission-counter competition-id)))
)
