;; Low Stakes Task Amplifier
;; A smart contract that boosts the priority of low-stakes tasks to make them feel more urgent

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-completed (err u102))
(define-constant err-invalid-priority (err u103))
(define-constant err-invalid-multiplier (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var total-tasks-completed uint u0)
(define-data-var total-amplification-applied uint u0)

;; Data Maps
(define-map tasks
  { task-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    base-priority: uint,
    amplified-priority: uint,
    amplification-multiplier: uint,
    created-at: uint,
    completed-at: (optional uint),
    is-completed: bool,
    completion-score: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    total-tasks: uint,
    completed-tasks: uint,
    total-score: uint,
    average-priority: uint,
    last-task-id: uint
  }
)

(define-map amplification-history
  { task-id: uint, timestamp: uint }
  {
    old-priority: uint,
    new-priority: uint,
    multiplier: uint,
    amplifier: principal
  }
)

;; Private Functions

(define-private (calculate-amplified-priority (base-priority uint) (multiplier uint))
  (let
    (
      (amplified (* base-priority multiplier))
      (max-priority u100)
    )
    (if (> amplified max-priority)
      max-priority
      amplified
    )
  )
)

(define-private (calculate-completion-score (base-priority uint) (amplified-priority uint) (time-taken uint))
  (let
    (
      (priority-factor (/ (* amplified-priority u100) (+ base-priority u1)))
      (time-factor (if (< time-taken u100) u200 (/ u10000 time-taken)))
      (raw-score (/ (* priority-factor time-factor) u100))
    )
    (if (> raw-score u1000)
      u1000
      raw-score
    )
  )
)

(define-private (update-user-stats (user principal) (task-id uint) (is-completion bool) (score uint))
  (let
    (
      (current-stats (default-to
        { total-tasks: u0, completed-tasks: u0, total-score: u0, average-priority: u0, last-task-id: u0 }
        (map-get? user-stats { user: user })
      ))
      (new-total-tasks (if is-completion (get total-tasks current-stats) (+ (get total-tasks current-stats) u1)))
      (new-completed (if is-completion (+ (get completed-tasks current-stats) u1) (get completed-tasks current-stats)))
      (new-total-score (+ (get total-score current-stats) score))
      (new-avg (if (> new-completed u0) (/ new-total-score new-completed) u0))
    )
    (map-set user-stats
      { user: user }
      {
        total-tasks: new-total-tasks,
        completed-tasks: new-completed,
        total-score: new-total-score,
        average-priority: new-avg,
        last-task-id: task-id
      }
    )
    (ok true)
  )
)

;; Public Functions

(define-public (register-task (title (string-ascii 100)) (description (string-ascii 500)) (base-priority uint))
  (let
    (
      (task-id (+ (var-get task-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (and (>= base-priority u1) (<= base-priority u10)) err-invalid-priority)
    (var-set task-counter task-id)
    (map-set tasks
      { task-id: task-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        base-priority: base-priority,
        amplified-priority: base-priority,
        amplification-multiplier: u1,
        created-at: current-block,
        completed-at: none,
        is-completed: false,
        completion-score: u0
      }
    )
    (unwrap-panic (update-user-stats tx-sender task-id false u0))
    (ok task-id)
  )
)

(define-public (amplify-task-priority (task-id uint) (multiplier uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! (not (get is-completed task)) err-already-completed)
    (asserts! (and (>= multiplier u1) (<= multiplier u10)) err-invalid-multiplier)
    (let
      (
        (old-priority (get amplified-priority task))
        (new-priority (calculate-amplified-priority (get base-priority task) multiplier))
      )
      (map-set tasks
        { task-id: task-id }
        (merge task {
          amplified-priority: new-priority,
          amplification-multiplier: multiplier
        })
      )
      (map-set amplification-history
        { task-id: task-id, timestamp: current-block }
        {
          old-priority: old-priority,
          new-priority: new-priority,
          multiplier: multiplier,
          amplifier: tx-sender
        }
      )
      (var-set total-amplification-applied (+ (var-get total-amplification-applied) u1))
      (ok new-priority)
    )
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! (not (get is-completed task)) err-already-completed)
    (let
      (
        (time-taken (- current-block (get created-at task)))
        (score (calculate-completion-score 
          (get base-priority task) 
          (get amplified-priority task) 
          time-taken
        ))
      )
      (map-set tasks
        { task-id: task-id }
        (merge task {
          completed-at: (some current-block),
          is-completed: true,
          completion-score: score
        })
      )
      (var-set total-tasks-completed (+ (var-get total-tasks-completed) u1))
      (unwrap-panic (update-user-stats tx-sender task-id true score))
      (ok score)
    )
  )
)

(define-public (update-task-description (task-id uint) (new-description (string-ascii 500)))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! (not (get is-completed task)) err-already-completed)
    (map-set tasks
      { task-id: task-id }
      (merge task { description: new-description })
    )
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-task (task-id uint))
  (ok (map-get? tasks { task-id: task-id }))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats { user: user }))
)

(define-read-only (get-amplified-priority (task-id uint) (multiplier uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (ok (calculate-amplified-priority (get base-priority task) multiplier))
  )
)

(define-read-only (get-amplification-history (task-id uint) (timestamp uint))
  (ok (map-get? amplification-history { task-id: task-id, timestamp: timestamp }))
)

(define-read-only (get-task-counter)
  (ok (var-get task-counter))
)

(define-read-only (get-total-completed)
  (ok (var-get total-tasks-completed))
)

(define-read-only (get-total-amplifications)
  (ok (var-get total-amplification-applied))
)

(define-read-only (is-task-owner (task-id uint) (user principal))
  (match (map-get? tasks { task-id: task-id })
    task (ok (is-eq user (get owner task)))
    (err err-not-found)
  )
)

(define-read-only (get-completion-rate (user principal))
  (match (map-get? user-stats { user: user })
    stats 
      (let
        ((total (get total-tasks stats))
         (completed (get completed-tasks stats)))
        (if (> total u0)
          (ok (/ (* completed u100) total))
          (ok u0)
        )
      )
    (ok u0)
  )
)

;; title: low-stakes-task-amplifier
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

