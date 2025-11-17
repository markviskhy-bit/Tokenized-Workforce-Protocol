(define-data-var admin principal tx-sender)

(define-data-var worker-count uint u0)

(define-data-var project-count uint u0)

(define-data-var min-stake uint u1)

(define-data-var token-scale uint u1)

(define-map workers
  { account: principal }
  { active: bool,
    stake: uint,
    reputation: uint,
    joined-height: uint })

(define-map projects
  { id: uint }
  { creator: principal,
    title: (string-ascii 64),
    description: (string-utf8 256),
    reward: uint,
    created-height: uint,
    active: bool })

(define-map assignments
  { id: uint, worker: principal }
  { accepted: bool,
    completed: bool,
    completion-height: uint })

(define-map balances
  { owner: principal }
  { amount: uint })

(define-constant err-unauthorized (err u100))
(define-constant err-not-worker (err u101))
(define-constant err-project-not-found (err u102))
(define-constant err-project-inactive (err u103))
(define-constant err-already-assigned (err u104))
(define-constant err-not-assigned (err u105))
(define-constant err-not-active-assignment (err u106))
(define-constant err-insufficient-stake (err u107))
(define-constant err-insufficient-balance (err u108))

(define-read-only (get-admin)
  (ok (var-get admin)))

(define-public (set-admin (new-admin principal))
  (if (is-eq tx-sender (var-get admin))
      (begin
        (var-set admin new-admin)
        (ok true))
      err-unauthorized))

(define-public (set-min-stake (amount uint))
  (if (is-eq tx-sender (var-get admin))
      (begin
        (var-set min-stake amount)
        (ok true))
      err-unauthorized))

(define-public (set-token-scale (scale uint))
  (if (is-eq tx-sender (var-get admin))
      (begin
        (var-set token-scale scale)
        (ok true))
      err-unauthorized))

(define-read-only (get-params)
  (ok { min-stake: (var-get min-stake),
        token-scale: (var-get token-scale) }))

(define-read-only (get-worker-count)
  (ok (var-get worker-count)))

(define-read-only (get-project-count)
  (ok (var-get project-count)))

(define-read-only (get-current-height)
  (ok stacks-block-height))

(define-read-only (get-current-time)
  (ok (default-to u0 (get-stacks-block-info? time stacks-block-height))))

(define-read-only (get-balance (owner principal))
  (match (map-get? balances { owner: owner }) entry
    (ok (get amount entry))
    (ok u0)))

(define-private (set-balance (owner principal) (amount uint))
  (match (map-get? balances { owner: owner }) entry
    (begin
      (map-set balances { owner: owner } { amount: amount })
      (ok true))
    (begin
      (map-insert balances { owner: owner } { amount: amount })
      (ok true))))

(define-private (add-balance (owner principal) (amount uint))
  (let ((current (unwrap-panic (get-balance owner))))
    (set-balance owner (+ current amount))))

(define-private (sub-balance (owner principal) (amount uint))
  (let ((current (unwrap-panic (get-balance owner))))
    (if (>= current amount)
        (set-balance owner (- current amount))
        err-insufficient-balance)))

(define-private (assert-worker (account principal))
  (match (map-get? workers { account: account }) worker
    (if (get active worker)
        (ok worker)
        err-not-worker)
    err-not-worker))

(define-read-only (is-worker (account principal))
  (match (map-get? workers { account: account }) worker
    (ok (get active worker))
    (ok false)))

(define-read-only (get-worker (account principal))
  (match (map-get? workers { account: account }) worker
    (ok worker)
    err-not-worker))

(define-public (register-worker)
  (match (map-get? workers { account: tx-sender }) existing
    (ok true)
    (let
      ((stake (var-get min-stake)))
      (begin
        (map-insert workers
          { account: tx-sender }
          { active: true,
            stake: stake,
            reputation: u0,
            joined-height: stacks-block-height })
        (var-set worker-count (+ (var-get worker-count) u1))
        (ok true)))))

(define-public (deactivate-worker)
  (match (map-get? workers { account: tx-sender }) worker
    (begin
      (map-set workers
        { account: tx-sender }
        { active: false,
          stake: (get stake worker),
          reputation: (get reputation worker),
          joined-height: (get joined-height worker) })
      (ok true))
    err-not-worker))

(define-read-only (get-project (project-id uint))
  (match (map-get? projects { id: project-id }) project
    (ok project)
    err-project-not-found))

(define-public (create-project (title (string-ascii 64)) (description (string-utf8 256)) (reward uint))
  (let
    ((next-id (+ (var-get project-count) u1))
     (h stacks-block-height))
    (begin
      (map-insert projects
        { id: next-id }
        { creator: tx-sender,
          title: title,
          description: description,
          reward: reward,
          created-height: h,
          active: true })
      (var-set project-count next-id)
      (ok next-id))))

(define-public (deactivate-project (project-id uint))
  (match (map-get? projects { id: project-id }) project
    (if (is-eq tx-sender (get creator project))
        (begin
          (map-set projects
            { id: project-id }
            { creator: (get creator project),
              title: (get title project),
              description: (get description project),
              reward: (get reward project),
              created-height: (get created-height project),
              active: false })
          (ok true))
        err-unauthorized)
    err-project-not-found))

(define-read-only (get-assignment (project-id uint) (worker principal))
  (match (map-get? assignments { id: project-id, worker: worker }) a
    (ok a)
    err-not-assigned))

(define-public (accept-assignment (project-id uint))
  (let ((worker (unwrap! (assert-worker tx-sender) err-not-worker)))
    (match (map-get? projects { id: project-id }) project
      (if (get active project)
          (match (map-get? assignments { id: project-id, worker: tx-sender }) existing
            err-already-assigned
            (begin
              (map-insert assignments
                { id: project-id, worker: tx-sender }
                { accepted: true,
                  completed: false,
                  completion-height: u0 })
              (ok true)))
          err-project-inactive)
      err-project-not-found)))

(define-public (complete-assignment (project-id uint))
  (let ((worker (unwrap! (assert-worker tx-sender) err-not-worker)))
    (match (map-get? assignments { id: project-id, worker: tx-sender }) a
      (if (and (get accepted a) (not (get completed a)))
          (match (map-get? projects { id: project-id }) project
            (begin
              (map-set assignments
                { id: project-id, worker: tx-sender }
                { accepted: true,
                  completed: true,
                  completion-height: stacks-block-height })
              (let ((reward (* (get reward project) (var-get token-scale))))
                (begin
                  (unwrap! (add-balance tx-sender reward) err-insufficient-balance)
                  (map-set workers
                    { account: tx-sender }
                    { active: (get active worker),
                      stake: (get stake worker),
                      reputation: (+ (get reputation worker) reward),
                      joined-height: (get joined-height worker) })
                  (ok true))))
            err-project-not-found)
          err-not-active-assignment)
      err-not-assigned)))

(define-public (transfer-tokens (to principal) (amount uint))
  (let ((from tx-sender))
    (begin
      (unwrap! (sub-balance from amount) err-insufficient-balance)
      (add-balance to amount))) )

(define-read-only (is-project-active (project-id uint))
  (match (map-get? projects { id: project-id }) project
    (ok (get active project))
    err-project-not-found))

(define-read-only (get-project-reward (project-id uint))
  (match (map-get? projects { id: project-id }) project
    (ok (get reward project))
    err-project-not-found))

(define-read-only (get-config)
  (ok { admin: (var-get admin),
        worker-count: (var-get worker-count) }))
