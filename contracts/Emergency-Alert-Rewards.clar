(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-UNAUTHORIZED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INVALID-SEVERITY (err u107))
(define-constant ERR-REWARD-ALREADY-CLAIMED (err u108))
(define-constant ERR-ALERT-EXPIRED (err u109))

(define-constant ALERT-STATUS-PENDING u0)
(define-constant ALERT-STATUS-VERIFIED u1)
(define-constant ALERT-STATUS-REJECTED u2)
(define-constant ALERT-STATUS-RESOLVED u3)

(define-constant SEVERITY-LOW u1)
(define-constant SEVERITY-MEDIUM u2)
(define-constant SEVERITY-HIGH u3)
(define-constant SEVERITY-CRITICAL u4)

(define-constant BASE-REWARD u1000000)
(define-constant VERIFICATION-THRESHOLD u3)
(define-constant ALERT-EXPIRATION-WINDOW u144)

(define-data-var next-alert-id uint u1)
(define-data-var contract-balance uint u0)
(define-data-var total-alerts uint u0)
(define-data-var total-verified-alerts uint u0)
(define-data-var minimum-stake uint u100000)

(define-map alerts
    { alert-id: uint }
    {
        reporter: principal,
        location: (string-ascii 100),
        description: (string-ascii 500),
        severity: uint,
        status: uint,
        timestamp: uint,
        verification-votes: uint,
        rejection-votes: uint,
        reward-amount: uint,
        reward-claimed: bool,
    }
)

(define-map verifiers
    {
        verifier: principal,
        alert-id: uint,
    }
    {
        vote: bool,
        stake: uint,
    }
)

(define-map user-stats
    { user: principal }
    {
        alerts-reported: uint,
        alerts-verified: uint,
        total-rewards-earned: uint,
        verification-accuracy: uint,
        reputation-score: uint,
    }
)

(define-map authorized-verifiers
    { verifier: principal }
    {
        authorized: bool,
        stake-required: uint,
    }
)

(define-private (calculate-reward (severity uint))
    (let ((multiplier (if (is-eq severity SEVERITY-LOW)
            u1
            (if (is-eq severity SEVERITY-MEDIUM)
                u2
                (if (is-eq severity SEVERITY-HIGH)
                    u3
                    u4
                )
            )
        )))
        (* BASE-REWARD multiplier)
    )
)

(define-private (is-valid-severity (severity uint))
    (and (>= severity SEVERITY-LOW) (<= severity SEVERITY-CRITICAL))
)

(define-private (is-alert-expired (alert-timestamp uint))
    (> (- burn-block-height alert-timestamp) ALERT-EXPIRATION-WINDOW)
)

(define-private (update-user-stats
        (user principal)
        (stat-type (string-ascii 20))
        (increment uint)
    )
    (let ((current-stats (default-to {
            alerts-reported: u0,
            alerts-verified: u0,
            total-rewards-earned: u0,
            verification-accuracy: u0,
            reputation-score: u0,
        }
            (map-get? user-stats { user: user })
        )))
        (map-set user-stats { user: user }
            (if (is-eq stat-type "alerts-reported")
                (merge current-stats { alerts-reported: (+ (get alerts-reported current-stats) increment) })
                (if (is-eq stat-type "alerts-verified")
                    (merge current-stats { alerts-verified: (+ (get alerts-verified current-stats) increment) })
                    (if (is-eq stat-type "total-rewards")
                        (merge current-stats { total-rewards-earned: (+ (get total-rewards-earned current-stats) increment) })
                        current-stats
                    )
                )
            ))
    )
)

(define-read-only (get-alert (alert-id uint))
    (map-get? alerts { alert-id: alert-id })
)

(define-read-only (get-user-stats (user principal))
    (map-get? user-stats { user: user })
)

(define-read-only (get-contract-stats)
    {
        total-alerts: (var-get total-alerts),
        total-verified-alerts: (var-get total-verified-alerts),
        contract-balance: (var-get contract-balance),
        next-alert-id: (var-get next-alert-id),
    }
)

(define-read-only (is-authorized-verifier (verifier principal))
    (default-to false
        (get authorized (map-get? authorized-verifiers { verifier: verifier }))
    )
)

(define-read-only (get-verification-vote
        (verifier principal)
        (alert-id uint)
    )
    (map-get? verifiers {
        verifier: verifier,
        alert-id: alert-id,
    })
)

(define-public (fund-contract)
    (let ((amount (stx-get-balance tx-sender)))
        (if (> amount u0)
            (begin
                (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
                (var-set contract-balance (+ (var-get contract-balance) amount))
                (ok amount)
            )
            (err u0)
        )
    )
)

(define-public (authorize-verifier
        (verifier principal)
        (stake-required uint)
    )
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (map-set authorized-verifiers { verifier: verifier } {
                authorized: true,
                stake-required: stake-required,
            })
            (ok true)
        )
        ERR-OWNER-ONLY
    )
)

(define-public (report-emergency
        (location (string-ascii 100))
        (description (string-ascii 500))
        (severity uint)
    )
    (let (
            (alert-id (var-get next-alert-id))
            (current-block burn-block-height)
        )
        (asserts! (is-valid-severity severity) ERR-INVALID-SEVERITY)
        (asserts! (> (len location) u0) ERR-NOT-FOUND)
        (asserts! (> (len description) u0) ERR-NOT-FOUND)
        (map-set alerts { alert-id: alert-id } {
            reporter: tx-sender,
            location: location,
            description: description,
            severity: severity,
            status: ALERT-STATUS-PENDING,
            timestamp: current-block,
            verification-votes: u0,
            rejection-votes: u0,
            reward-amount: (calculate-reward severity),
            reward-claimed: false,
        })
        (var-set next-alert-id (+ alert-id u1))
        (var-set total-alerts (+ (var-get total-alerts) u1))
        (update-user-stats tx-sender "alerts-reported" u1)
        (ok alert-id)
    )
)

(define-public (verify-alert
        (alert-id uint)
        (is-valid bool)
        (stake-amount uint)
    )
    (let (
            (alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND))
            (existing-vote (map-get? verifiers {
                verifier: tx-sender,
                alert-id: alert-id,
            }))
        )
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        (asserts! (is-eq (get status alert) ALERT-STATUS-PENDING)
            ERR-INVALID-STATUS
        )
        (asserts! (not (is-alert-expired (get timestamp alert)))
            ERR-ALERT-EXPIRED
        )
        (asserts! (>= stake-amount (var-get minimum-stake))
            ERR-INSUFFICIENT-FUNDS
        )
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        (map-set verifiers {
            verifier: tx-sender,
            alert-id: alert-id,
        } {
            vote: is-valid,
            stake: stake-amount,
        })
        (if is-valid
            (map-set alerts { alert-id: alert-id }
                (merge alert { verification-votes: (+ (get verification-votes alert) u1) })
            )
            (map-set alerts { alert-id: alert-id }
                (merge alert { rejection-votes: (+ (get rejection-votes alert) u1) })
            )
        )
        (let ((updated-alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND)))
            (if (>= (get verification-votes updated-alert) VERIFICATION-THRESHOLD)
                (begin
                    (map-set alerts { alert-id: alert-id }
                        (merge updated-alert { status: ALERT-STATUS-VERIFIED })
                    )
                    (var-set total-verified-alerts
                        (+ (var-get total-verified-alerts) u1)
                    )
                    (ok "alert-verified")
                )
                (if (>= (get rejection-votes updated-alert)
                        VERIFICATION-THRESHOLD
                    )
                    (begin
                        (map-set alerts { alert-id: alert-id }
                            (merge updated-alert { status: ALERT-STATUS-REJECTED })
                        )
                        (ok "alert-rejected")
                    )
                    (ok "vote-recorded")
                )
            )
        )
    )
)

(define-public (claim-reward (alert-id uint))
    (let ((alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND)))
        (asserts! (is-eq (get reporter alert) tx-sender) ERR-UNAUTHORIZED)
        (asserts! (is-eq (get status alert) ALERT-STATUS-VERIFIED)
            ERR-INVALID-STATUS
        )
        (asserts! (not (get reward-claimed alert)) ERR-REWARD-ALREADY-CLAIMED)
        (asserts! (>= (var-get contract-balance) (get reward-amount alert))
            ERR-INSUFFICIENT-FUNDS
        )
        (try! (as-contract (stx-transfer? (get reward-amount alert) tx-sender (get reporter alert))))
        (map-set alerts { alert-id: alert-id }
            (merge alert { reward-claimed: true })
        )
        (var-set contract-balance
            (- (var-get contract-balance) (get reward-amount alert))
        )
        (update-user-stats tx-sender "total-rewards" (get reward-amount alert))
        (ok (get reward-amount alert))
    )
)

(define-public (resolve-alert (alert-id uint))
    (let ((alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND)))
        (asserts!
            (or (is-eq tx-sender CONTRACT-OWNER) (is-eq tx-sender (get reporter alert)))
            ERR-UNAUTHORIZED
        )
        (asserts! (is-eq (get status alert) ALERT-STATUS-VERIFIED)
            ERR-INVALID-STATUS
        )
        (map-set alerts { alert-id: alert-id }
            (merge alert { status: ALERT-STATUS-RESOLVED })
        )
        (ok true)
    )
)

(define-public (update-minimum-stake (new-stake uint))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (var-set minimum-stake new-stake)
            (ok new-stake)
        )
        ERR-OWNER-ONLY
    )
)

(define-public (withdraw-stake (alert-id uint))
    (let (
            (vote-info (unwrap! (get-verification-vote tx-sender alert-id) ERR-NOT-FOUND))
            (alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND))
            (stake-amount (get stake vote-info))
        )
        (asserts!
            (or
                (is-eq (get status alert) ALERT-STATUS-VERIFIED)
                (is-eq (get status alert) ALERT-STATUS-REJECTED)
                (is-eq (get status alert) ALERT-STATUS-RESOLVED)
                (is-alert-expired (get timestamp alert))
            )
            ERR-INVALID-STATUS
        )
        (try! (as-contract (stx-transfer? stake-amount tx-sender tx-sender)))
        (map-delete verifiers {
            verifier: tx-sender,
            alert-id: alert-id,
        })
        (ok stake-amount)
    )
)

(define-public (expire-alert (alert-id uint))
    (let ((alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND)))
        (asserts! (is-eq (get status alert) ALERT-STATUS-PENDING)
            ERR-INVALID-STATUS
        )
        (asserts! (is-alert-expired (get timestamp alert)) ERR-ALERT-EXPIRED)
        (map-set alerts { alert-id: alert-id }
            (merge alert { status: ALERT-STATUS-REJECTED })
        )
        (ok true)
    )
)

(define-map sponsor-pools
    { alert-id: uint }
    { total: uint }
)

(define-map sponsorships
    {
        alert-id: uint,
        sponsor: principal,
    }
    { amount: uint }
)

(define-read-only (get-sponsor-pool (alert-id uint))
    (default-to { total: u0 } (map-get? sponsor-pools { alert-id: alert-id }))
)

(define-read-only (get-sponsorship
        (alert-id uint)
        (sponsor principal)
    )
    (map-get? sponsorships {
        alert-id: alert-id,
        sponsor: sponsor,
    })
)

(define-public (sponsor-alert
        (alert-id uint)
        (amount uint)
    )
    (let (
            (alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND))
            (pool (default-to { total: u0 }
                (map-get? sponsor-pools { alert-id: alert-id })
            ))
            (existing (default-to { amount: u0 }
                (map-get? sponsorships {
                    alert-id: alert-id,
                    sponsor: tx-sender,
                })
            ))
            (new-amount (+ (get amount existing) amount))
            (new-total (+ (get total pool) amount))
        )
        (asserts! (is-eq (get status alert) ALERT-STATUS-PENDING)
            ERR-INVALID-STATUS
        )
        (asserts! (> amount u0) ERR-INSUFFICIENT-FUNDS)
        (asserts! (not (is-alert-expired (get timestamp alert)))
            ERR-ALERT-EXPIRED
        )
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set sponsorships {
            alert-id: alert-id,
            sponsor: tx-sender,
        } { amount: new-amount }
        )
        (map-set sponsor-pools { alert-id: alert-id } { total: new-total })
        (ok new-amount)
    )
)

(define-public (cancel-sponsorship (alert-id uint))
    (let (
            (alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND))
            (rec (unwrap!
                (map-get? sponsorships {
                    alert-id: alert-id,
                    sponsor: tx-sender,
                })
                ERR-NOT-FOUND
            ))
            (amount (get amount rec))
            (pool (default-to { total: u0 }
                (map-get? sponsor-pools { alert-id: alert-id })
            ))
            (allowed (or
                (is-eq (get status alert) ALERT-STATUS-PENDING)
                (is-eq (get status alert) ALERT-STATUS-REJECTED)
                (is-alert-expired (get timestamp alert))
            ))
            (new-total (- (get total pool) amount))
        )
        (asserts! allowed ERR-INVALID-STATUS)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-delete sponsorships {
            alert-id: alert-id,
            sponsor: tx-sender,
        })
        (map-set sponsor-pools { alert-id: alert-id } { total: new-total })
        (ok amount)
    )
)

(define-public (claim-sponsor-bonus (alert-id uint))
    (let (
            (alert (unwrap! (get-alert alert-id) ERR-NOT-FOUND))
            (pool (default-to { total: u0 }
                (map-get? sponsor-pools { alert-id: alert-id })
            ))
            (amount (get total pool))
        )
        (asserts! (is-eq (get reporter alert) tx-sender) ERR-UNAUTHORIZED)
        (asserts!
            (or (is-eq (get status alert) ALERT-STATUS-VERIFIED) (is-eq (get status alert) ALERT-STATUS-RESOLVED))
            ERR-INVALID-STATUS
        )
        (asserts! (> amount u0) ERR-INSUFFICIENT-FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender (get reporter alert))))
        (map-set sponsor-pools { alert-id: alert-id } { total: u0 })
        (ok amount)
    )
)
