;; OpenRoot DAO - Root Democracy Governance Contract
;; A decentralized autonomous organization with skill-weighted voting and liquid democracy

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-proposal-closed (err u105))
(define-constant err-insufficient-power (err u106))

;; Data Variables
(define-data-var proposal-count uint u0)
(define-data-var min-proposal-threshold uint u100)
(define-data-var voting-period uint u1440) ;; ~10 days in blocks (assuming 10 min blocks)

;; Data Maps

;; Member registry with reputation scores
(define-map members
    principal
    {
        reputation: uint,
        expertise-areas: (list 5 (string-ascii 50)),
        joined-at: uint,
        total-votes: uint,
        successful-proposals: uint
    }
)

;; Voting delegation - who delegates to whom
(define-map delegations
    principal ;; delegator
    {
        delegate: principal,
        domains: (list 5 (string-ascii 50)),
        active: bool
    }
)

;; Proposals
(define-map proposals
    uint ;; proposal-id
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        category: (string-ascii 50),
        amount: uint,
        recipient: principal,
        votes-for: uint,
        votes-against: uint,
        conviction-score: uint,
        start-block: uint,
        end-block: uint,
        executed: bool,
        passed: bool
    }
)

;; Vote records
(define-map votes
    {proposal-id: uint, voter: principal}
    {
        vote-power: uint,
        support: bool,
        conviction: uint,
        block-height: uint
    }
)

;; Expertise scores by domain
(define-map expertise
    {member: principal, domain: (string-ascii 50)}
    uint ;; expertise score (0-1000)
)

;; Treasury balance tracking
(define-data-var treasury-balance uint u0)

;; Read-only functions

(define-read-only (get-member (member principal))
    (map-get? members member)
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes {proposal-id: proposal-id, voter: voter})
)

(define-read-only (get-delegation (delegator principal))
    (map-get? delegations delegator)
)

(define-read-only (get-expertise (member principal) (domain (string-ascii 50)))
    (default-to u0 (map-get? expertise {member: member, domain: domain}))
)

(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

(define-read-only (calculate-voting-power (member principal) (domain (string-ascii 50)))
    (let
        (
            (member-data (unwrap! (map-get? members member) u0))
            (base-power (get reputation member-data))
            (expertise-score (get-expertise member domain))
        )
        ;; Voting power = base reputation + (expertise * 2)
        (+ base-power (* expertise-score u2))
    )
)

;; Public functions

;; Register as a member
(define-public (register-member (expertise-areas (list 5 (string-ascii 50))))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? members caller)) err-already-exists)
        (ok (map-set members caller {
            reputation: u100,
            expertise-areas: expertise-areas,
            joined-at: block-height,
            total-votes: u0,
            successful-proposals: u0
        }))
    )
)

;; Delegate voting power
(define-public (delegate-votes (delegate principal) (domains (list 5 (string-ascii 50))))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-some (map-get? members caller)) err-not-found)
        (asserts! (is-some (map-get? members delegate)) err-not-found)
        (ok (map-set delegations caller {
            delegate: delegate,
            domains: domains,
            active: true
        }))
    )
)

;; Revoke delegation
(define-public (revoke-delegation)
    (let
        (
            (caller tx-sender)
            (delegation-data (unwrap! (map-get? delegations caller) err-not-found))
        )
        (ok (map-set delegations caller (merge delegation-data {active: false})))
    )
)

;; Create a proposal
(define-public (create-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (category (string-ascii 50))
    (amount uint)
    (recipient principal))
    (let
        (
            (caller tx-sender)
            (member-data (unwrap! (map-get? members caller) err-unauthorized))
            (new-proposal-id (+ (var-get proposal-count) u1))
            (voting-power (calculate-voting-power caller category))
        )
        (asserts! (>= (get reputation member-data) (var-get min-proposal-threshold)) err-insufficient-power)
        (asserts! (> amount u0) err-invalid-input)
        
        (map-set proposals new-proposal-id {
            proposer: caller,
            title: title,
            description: description,
            category: category,
            amount: amount,
            recipient: recipient,
            votes-for: u0,
            votes-against: u0,
            conviction-score: u0,
            start-block: block-height,
            end-block: (+ block-height (var-get voting-period)),
            executed: false,
            passed: false
        })
        
        (var-set proposal-count new-proposal-id)
        (ok new-proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
    (let
        (
            (caller tx-sender)
            (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
            (member-data (unwrap! (map-get? members caller) err-unauthorized))
            (category (get category proposal-data))
            (voting-power (calculate-voting-power caller category))
            (conviction (calculate-conviction caller))
        )
        (asserts! (< block-height (get end-block proposal-data)) err-proposal-closed)
        (asserts! (not (get executed proposal-data)) err-proposal-closed)
        
        ;; Record the vote
        (map-set votes {proposal-id: proposal-id, voter: caller} {
            vote-power: voting-power,
            support: support,
            conviction: conviction,
            block-height: block-height
        })
        
        ;; Update proposal vote counts
        (if support
            (map-set proposals proposal-id (merge proposal-data {
                votes-for: (+ (get votes-for proposal-data) voting-power),
                conviction-score: (+ (get conviction-score proposal-data) conviction)
            }))
            (map-set proposals proposal-id (merge proposal-data {
                votes-against: (+ (get votes-against proposal-data) voting-power)
            }))
        )
        
        ;; Update member stats
        (map-set members caller (merge member-data {
            total-votes: (+ (get total-votes member-data) u1)
        }))
        
        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
            (proposer (get proposer proposal-data))
            (proposer-data (unwrap! (map-get? members proposer) err-not-found))
        )
        (asserts! (>= block-height (get end-block proposal-data)) err-proposal-closed)
        (asserts! (not (get executed proposal-data)) err-already-exists)
        
        (let
            (
                (votes-for (get votes-for proposal-data))
                (votes-against (get votes-against proposal-data))
                (total-votes (+ votes-for votes-against))
                (passed (and (> votes-for votes-against) (> total-votes u0)))
            )
            
            ;; Mark as executed
            (map-set proposals proposal-id (merge proposal-data {
                executed: true,
                passed: passed
            }))
            
            ;; Update proposer reputation if passed
            (if passed
                (begin
                    (map-set members proposer (merge proposer-data {
                        reputation: (+ (get reputation proposer-data) u50),
                        successful-proposals: (+ (get successful-proposals proposer-data) u1)
                    }))
                    (ok true)
                )
                (ok false)
            )
        )
    )
)

;; Update expertise score
(define-public (update-expertise (member principal) (domain (string-ascii 50)) (score uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= score u1000) err-invalid-input)
        (ok (map-set expertise {member: member, domain: domain} score))
    )
)

;; Deposit to treasury
(define-public (deposit-treasury (amount uint))
    (begin
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Private functions

(define-private (calculate-conviction (member principal))
    (let
        (
            (member-data (unwrap! (map-get? members member) u0))
            (blocks-active (- block-height (get joined-at member-data)))
            (participation-rate (get total-votes member-data))
        )
        ;; Conviction = (blocks active / 1000) + (participation * 10)
        (+ (/ blocks-active u1000) (* participation-rate u10))
    )
)

;; Admin functions

(define-public (set-min-proposal-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set min-proposal-threshold new-threshold))
    )
)

(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set voting-period new-period))
    )
)
