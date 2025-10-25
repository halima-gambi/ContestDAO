;; title: ContestDAO
;; version: 1.0.0
;; summary: Peer-judged design evaluation framework for creative contests
;; description: A decentralized platform for creating design contests, submitting entries,
;;              and conducting peer-based judging to determine winners fairly and transparently.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-contest-closed (err u104))
(define-constant err-contest-active (err u105))
(define-constant err-invalid-params (err u106))
(define-constant err-already-submitted (err u107))
(define-constant err-already-judged (err u108))
(define-constant err-cannot-judge-own (err u109))
(define-constant err-insufficient-balance (err u110))

;; data vars
(define-data-var contest-nonce uint u0)
(define-data-var submission-nonce uint u0)

;; data maps
;; Contest structure
(define-map contests
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        prize-pool: uint,
        submission-deadline: uint,
        judging-deadline: uint,
        min-judges: uint,
        is-finalized: bool,
        winner: (optional principal)
    }
)

;; Submission structure
(define-map submissions
    uint
    {
        contest-id: uint,
        creator: principal,
        submission-uri: (string-ascii 256),
        timestamp: uint,
        total-score: uint,
        judge-count: uint
    }
)

;; Track submissions by contest
(define-map contest-submissions
    { contest-id: uint, submission-id: uint }
    bool
)

;; Track if a user has submitted to a contest
(define-map user-contest-submissions
    { contest-id: uint, user: principal }
    uint
)

;; Judging scores
(define-map judgments
    { submission-id: uint, judge: principal }
    { score: uint, feedback: (string-ascii 256) }
)

;; Track contest participation for judges
(define-map judge-participation
    { contest-id: uint, judge: principal }
    uint
)

;; public functions

;; Create a new contest
(define-public (create-contest
    (title (string-ascii 100))
    (description (string-ascii 500))
    (prize-pool uint)
    (submission-deadline uint)
    (judging-deadline uint)
    (min-judges uint))
    (let
        (
            (contest-id (var-get contest-nonce))
        )
        ;; Validate parameters
        (asserts! (> prize-pool u0) err-invalid-params)
        (asserts! (> submission-deadline stacks-block-height) err-invalid-params)
        (asserts! (> judging-deadline submission-deadline) err-invalid-params)
        (asserts! (> min-judges u0) err-invalid-params)

        ;; Transfer prize pool to contract
        (try! (stx-transfer? prize-pool tx-sender (as-contract tx-sender)))

        ;; Store contest
        (map-set contests contest-id {
            creator: tx-sender,
            title: title,
            description: description,
            prize-pool: prize-pool,
            submission-deadline: submission-deadline,
            judging-deadline: judging-deadline,
            min-judges: min-judges,
            is-finalized: false,
            winner: none
        })

        ;; Increment nonce
        (var-set contest-nonce (+ contest-id u1))

        (ok contest-id)
    )
)

;; Submit an entry to a contest
(define-public (submit-entry
    (contest-id uint)
    (submission-uri (string-ascii 256)))
    (let
        (
            (contest (unwrap! (map-get? contests contest-id) err-not-found))
            (submission-id (var-get submission-nonce))
        )
        ;; Validate contest is still accepting submissions
        (asserts! (<= stacks-block-height (get submission-deadline contest)) err-contest-closed)

        ;; Check user hasn't already submitted
        (asserts! (is-none (map-get? user-contest-submissions { contest-id: contest-id, user: tx-sender }))
                  err-already-submitted)

        ;; Store submission
        (map-set submissions submission-id {
            contest-id: contest-id,
            creator: tx-sender,
            submission-uri: submission-uri,
            timestamp: stacks-block-height,
            total-score: u0,
            judge-count: u0
        })

        ;; Track submission for contest
        (map-set contest-submissions { contest-id: contest-id, submission-id: submission-id } true)

        ;; Track user submission
        (map-set user-contest-submissions { contest-id: contest-id, user: tx-sender } submission-id)

        ;; Increment nonce
        (var-set submission-nonce (+ submission-id u1))

        (ok submission-id)
    )
)

;; Judge a submission (score out of 100)
(define-public (judge-submission
    (submission-id uint)
    (score uint)
    (feedback (string-ascii 256)))
    (let
        (
            (submission (unwrap! (map-get? submissions submission-id) err-not-found))
            (contest-id (get contest-id submission))
            (contest (unwrap! (map-get? contests contest-id) err-not-found))
        )
        ;; Validate score range
        (asserts! (<= score u100) err-invalid-params)

        ;; Check judging period is active
        (asserts! (> stacks-block-height (get submission-deadline contest)) err-contest-active)
        (asserts! (<= stacks-block-height (get judging-deadline contest)) err-contest-closed)

        ;; Cannot judge own submission
        (asserts! (not (is-eq tx-sender (get creator submission))) err-cannot-judge-own)

        ;; Check hasn't already judged this submission
        (asserts! (is-none (map-get? judgments { submission-id: submission-id, judge: tx-sender }))
                  err-already-judged)

        ;; Record judgment
        (map-set judgments
            { submission-id: submission-id, judge: tx-sender }
            { score: score, feedback: feedback })

        ;; Update submission scores
        (map-set submissions submission-id
            (merge submission {
                total-score: (+ (get total-score submission) score),
                judge-count: (+ (get judge-count submission) u1)
            })
        )

        ;; Track judge participation
        (map-set judge-participation
            { contest-id: contest-id, judge: tx-sender }
            (+ (default-to u0 (map-get? judge-participation { contest-id: contest-id, judge: tx-sender })) u1)
        )

        (ok true)
    )
)

;; Finalize contest and determine winner
(define-public (finalize-contest (contest-id uint))
    (let
        (
            (contest (unwrap! (map-get? contests contest-id) err-not-found))
        )
        ;; Only creator can finalize
        (asserts! (is-eq tx-sender (get creator contest)) err-unauthorized)

        ;; Check judging period is over
        (asserts! (> stacks-block-height (get judging-deadline contest)) err-contest-active)

        ;; Check not already finalized
        (asserts! (not (get is-finalized contest)) err-already-exists)

        ;; Mark as finalized
        (map-set contests contest-id
            (merge contest { is-finalized: true })
        )

        (ok true)
    )
)

;; Winner claims prize
(define-public (claim-prize (contest-id uint))
    (let
        (
            (contest (unwrap! (map-get? contests contest-id) err-not-found))
            (winner-submission-id (unwrap! (map-get? user-contest-submissions { contest-id: contest-id, user: tx-sender }) err-unauthorized))
        )
        ;; Check contest is finalized
        (asserts! (get is-finalized contest) err-contest-active)

        ;; Winner must be set through external determination (off-chain calculation or separate call)
        ;; For this version, we'll verify the caller has the winning submission
        (asserts! (is-some (get winner contest)) err-not-found)
        (asserts! (is-eq tx-sender (unwrap-panic (get winner contest))) err-unauthorized)

        ;; Transfer prize
        (try! (as-contract (stx-transfer? (get prize-pool contest) tx-sender (unwrap-panic (get winner contest)))))

        (ok true)
    )
)

;; Set winner (called by contest creator after finalization)
(define-public (set-winner (contest-id uint) (winner principal))
    (let
        (
            (contest (unwrap! (map-get? contests contest-id) err-not-found))
        )
        ;; Only creator can set winner
        (asserts! (is-eq tx-sender (get creator contest)) err-unauthorized)

        ;; Must be finalized
        (asserts! (get is-finalized contest) err-contest-active)

        ;; Verify winner has a submission
        (asserts! (is-some (map-get? user-contest-submissions { contest-id: contest-id, user: winner }))
                  err-not-found)

        ;; Set winner
        (map-set contests contest-id
            (merge contest { winner: (some winner) })
        )

        (ok true)
    )
)

;; read only functions

;; Get contest details
(define-read-only (get-contest (contest-id uint))
    (ok (map-get? contests contest-id))
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
    (ok (map-get? submissions submission-id))
)

;; Get average score for a submission
(define-read-only (get-average-score (submission-id uint))
    (let
        (
            (submission (unwrap! (map-get? submissions submission-id) err-not-found))
            (total (get total-score submission))
            (count (get judge-count submission))
        )
        (if (> count u0)
            (ok (/ total count))
            (ok u0)
        )
    )
)

;; Get judgment details
(define-read-only (get-judgment (submission-id uint) (judge principal))
    (ok (map-get? judgments { submission-id: submission-id, judge: judge }))
)

;; Get user's submission for a contest
(define-read-only (get-user-submission (contest-id uint) (user principal))
    (ok (map-get? user-contest-submissions { contest-id: contest-id, user: user }))
)

;; Check if submission belongs to contest
(define-read-only (is-contest-submission (contest-id uint) (submission-id uint))
    (ok (default-to false (map-get? contest-submissions { contest-id: contest-id, submission-id: submission-id })))
)

;; Get judge participation count
(define-read-only (get-judge-participation (contest-id uint) (judge principal))
    (ok (default-to u0 (map-get? judge-participation { contest-id: contest-id, judge: judge })))
)

;; Get current contest nonce
(define-read-only (get-contest-nonce)
    (ok (var-get contest-nonce))
)

;; Get current submission nonce
(define-read-only (get-submission-nonce)
    (ok (var-get submission-nonce))
)
