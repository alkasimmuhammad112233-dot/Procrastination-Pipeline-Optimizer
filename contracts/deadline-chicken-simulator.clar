;; Deadline Chicken Simulator
;; Calculates the optimal "last safe minute" to start tasks based on complexity and deadlines

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-completed (err u202))
(define-constant err-invalid-complexity (err u203))
(define-constant err-invalid-buffer (err u204))
(define-constant err-deadline-passed (err u205))
(define-constant err-unauthorized (err u206))
(define-constant err-invalid-deadline (err u207))

;; Risk Levels
(define-constant risk-low u1)
(define-constant risk-medium u2)
(define-constant risk-high u3)

;; Data Variables
(define-data-var deadline-counter uint u0)
(define-data-var total-deadlines-met uint u0)
(define-data-var total-deadlines-missed uint u0)
(define-data-var total-risk-assessments uint u0)

;; Data Maps
(define-map deadlines
  { deadline-id: uint }
  {
    owner: principal,
    task-name: (string-ascii 100),
    deadline-block: uint,
    complexity: uint,
    buffer-percentage: uint,
    calculated-start-block: uint,
    actual-start-block: (optional uint),
    completion-block: (optional uint),
    is-completed: bool,
    is-started: bool,
    risk-level: uint,
    performance-score: uint,
    created-at: uint
  }
)

(define-map user-performance
  { user: principal }
  {
    total-deadlines: uint,
    met-deadlines: uint,
    missed-deadlines: uint,
    average-score: uint,
    best-score: uint,
    total-score: uint,
    risk-taken-count: uint
  }
)

(define-map complexity-history
  { deadline-id: uint }
  {
    estimated-blocks: uint,
    actual-blocks: uint,
    accuracy-percentage: uint,
    adjustment-factor: uint
  }
)

(define-map risk-assessments
  { deadline-id: uint, assessment-block: uint }
  {
    risk-level: uint,
    blocks-remaining: uint,
    completion-probability: uint,
    assessor: principal
  }
)

;; Private Functions

(define-private (calculate-required-blocks (complexity uint) (buffer-percentage uint))
  (let
    (
      (base-blocks (* complexity u10))
      (buffer-blocks (/ (* base-blocks buffer-percentage) u100))
      (total-blocks (+ base-blocks buffer-blocks))
    )
    total-blocks
  )
)

(define-private (calculate-start-block (deadline-block uint) (required-blocks uint) (current-block uint))
  (if (> required-blocks deadline-block)
    current-block
    (let
      (
        (ideal-start (- deadline-block required-blocks))
      )
      (if (< ideal-start current-block)
        current-block
        ideal-start
      )
    )
  )
)

(define-private (assess-risk-level (blocks-until-deadline uint) (required-blocks uint))
  (let
    (
      (ratio (if (> required-blocks u0) (/ (* blocks-until-deadline u100) required-blocks) u100))
    )
    (if (>= ratio u150)
      risk-low
      (if (>= ratio u100)
        risk-medium
        risk-high
      )
    )
  )
)

(define-private (calculate-performance-score 
    (on-time bool) 
    (complexity uint) 
    (risk-level uint)
    (blocks-early uint))
  (let
    (
      (base-score (if on-time u500 u0))
      (complexity-bonus (* complexity u50))
      (risk-bonus (* risk-level u100))
      (early-bonus (if (> blocks-early u0) (/ blocks-early u2) u0))
      (total (+ (+ (+ base-score complexity-bonus) risk-bonus) early-bonus))
    )
    (if (> total u1000)
      u1000
      total
    )
  )
)

(define-private (update-user-performance 
    (user principal) 
    (is-completion bool)
    (is-met bool)
    (score uint))
  (let
    (
      (current-perf (default-to
        {
          total-deadlines: u0,
          met-deadlines: u0,
          missed-deadlines: u0,
          average-score: u0,
          best-score: u0,
          total-score: u0,
          risk-taken-count: u0
        }
        (map-get? user-performance { user: user })
      ))
      (new-total (if is-completion (+ (get total-deadlines current-perf) u1) (get total-deadlines current-perf)))
      (new-met (if (and is-completion is-met) (+ (get met-deadlines current-perf) u1) (get met-deadlines current-perf)))
      (new-missed (if (and is-completion (not is-met)) (+ (get missed-deadlines current-perf) u1) (get missed-deadlines current-perf)))
      (new-total-score (+ (get total-score current-perf) score))
      (new-avg (if (> new-total u0) (/ new-total-score new-total) u0))
      (new-best (if (> score (get best-score current-perf)) score (get best-score current-perf)))
    )
    (map-set user-performance
      { user: user }
      {
        total-deadlines: new-total,
        met-deadlines: new-met,
        missed-deadlines: new-missed,
        average-score: new-avg,
        best-score: new-best,
        total-score: new-total-score,
        risk-taken-count: (get risk-taken-count current-perf)
      }
    )
    (ok true)
  )
)

;; Public Functions

(define-public (register-deadline 
    (task-name (string-ascii 100))
    (deadline-block uint)
    (complexity uint)
    (buffer-percentage uint))
  (let
    (
      (deadline-id (+ (var-get deadline-counter) u1))
      (current-block stacks-block-height)
      (required-blocks (calculate-required-blocks complexity buffer-percentage))
      (start-block (calculate-start-block deadline-block required-blocks current-block))
      (blocks-until (if (> deadline-block current-block) (- deadline-block current-block) u0))
      (risk (assess-risk-level blocks-until required-blocks))
    )
    (asserts! (> deadline-block current-block) err-invalid-deadline)
    (asserts! (and (>= complexity u1) (<= complexity u10)) err-invalid-complexity)
    (asserts! (and (>= buffer-percentage u0) (<= buffer-percentage u100)) err-invalid-buffer)
    
    (var-set deadline-counter deadline-id)
    (map-set deadlines
      { deadline-id: deadline-id }
      {
        owner: tx-sender,
        task-name: task-name,
        deadline-block: deadline-block,
        complexity: complexity,
        buffer-percentage: buffer-percentage,
        calculated-start-block: start-block,
        actual-start-block: none,
        completion-block: none,
        is-completed: false,
        is-started: false,
        risk-level: risk,
        performance-score: u0,
        created-at: current-block
      }
    )
    (unwrap-panic (update-user-performance tx-sender false false u0))
    (ok { deadline-id: deadline-id, start-block: start-block, risk-level: risk })
  )
)

(define-public (start-deadline (deadline-id uint))
  (let
    (
      (deadline-data (unwrap! (map-get? deadlines { deadline-id: deadline-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get owner deadline-data)) err-unauthorized)
    (asserts! (not (get is-started deadline-data)) err-already-completed)
    (asserts! (< current-block (get deadline-block deadline-data)) err-deadline-passed)
    
    (map-set deadlines
      { deadline-id: deadline-id }
      (merge deadline-data {
        actual-start-block: (some current-block),
        is-started: true
      })
    )
    (ok current-block)
  )
)

(define-public (complete-deadline (deadline-id uint))
  (let
    (
      (deadline-data (unwrap! (map-get? deadlines { deadline-id: deadline-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get owner deadline-data)) err-unauthorized)
    (asserts! (get is-started deadline-data) err-not-found)
    (asserts! (not (get is-completed deadline-data)) err-already-completed)
    
    (let
      (
        (deadline-block (get deadline-block deadline-data))
        (is-on-time (<= current-block deadline-block))
        (blocks-early (if is-on-time (- deadline-block current-block) u0))
        (score (calculate-performance-score 
          is-on-time 
          (get complexity deadline-data)
          (get risk-level deadline-data)
          blocks-early
        ))
        (start-block (default-to current-block (get actual-start-block deadline-data)))
        (actual-blocks (- current-block start-block))
        (required-blocks (calculate-required-blocks (get complexity deadline-data) (get buffer-percentage deadline-data)))
        (accuracy (if (> actual-blocks u0) (/ (* required-blocks u100) actual-blocks) u100))
      )
      (map-set deadlines
        { deadline-id: deadline-id }
        (merge deadline-data {
          completion-block: (some current-block),
          is-completed: true,
          performance-score: score
        })
      )
      (map-set complexity-history
        { deadline-id: deadline-id }
        {
          estimated-blocks: required-blocks,
          actual-blocks: actual-blocks,
          accuracy-percentage: accuracy,
          adjustment-factor: (if (> accuracy u100) (- accuracy u100) (- u100 accuracy))
        }
      )
      (if is-on-time
        (var-set total-deadlines-met (+ (var-get total-deadlines-met) u1))
        (var-set total-deadlines-missed (+ (var-get total-deadlines-missed) u1))
      )
      (unwrap-panic (update-user-performance tx-sender true is-on-time score))
      (ok { score: score, on-time: is-on-time, blocks-early: blocks-early })
    )
  )
)

(define-public (assess-current-risk (deadline-id uint))
  (let
    (
      (deadline-data (unwrap! (map-get? deadlines { deadline-id: deadline-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (not (get is-completed deadline-data)) err-already-completed)
    (asserts! (< current-block (get deadline-block deadline-data)) err-deadline-passed)
    
    (let
      (
        (blocks-remaining (- (get deadline-block deadline-data) current-block))
        (required-blocks (calculate-required-blocks (get complexity deadline-data) (get buffer-percentage deadline-data)))
        (current-risk (assess-risk-level blocks-remaining required-blocks))
        (probability (if (> required-blocks u0) 
          (/ (* blocks-remaining u100) required-blocks)
          u0
        ))
      )
      (map-set risk-assessments
        { deadline-id: deadline-id, assessment-block: current-block }
        {
          risk-level: current-risk,
          blocks-remaining: blocks-remaining,
          completion-probability: probability,
          assessor: tx-sender
        }
      )
      (var-set total-risk-assessments (+ (var-get total-risk-assessments) u1))
      (ok { risk: current-risk, blocks-remaining: blocks-remaining, probability: probability })
    )
  )
)

;; Read-Only Functions

(define-read-only (get-deadline (deadline-id uint))
  (ok (map-get? deadlines { deadline-id: deadline-id }))
)

(define-read-only (get-user-performance (user principal))
  (ok (map-get? user-performance { user: user }))
)

(define-read-only (get-complexity-history (deadline-id uint))
  (ok (map-get? complexity-history { deadline-id: deadline-id }))
)

(define-read-only (get-risk-assessment (deadline-id uint) (assessment-block uint))
  (ok (map-get? risk-assessments { deadline-id: deadline-id, assessment-block: assessment-block }))
)

(define-read-only (get-deadline-counter)
  (ok (var-get deadline-counter))
)

(define-read-only (get-total-met)
  (ok (var-get total-deadlines-met))
)

(define-read-only (get-total-missed)
  (ok (var-get total-deadlines-missed))
)

(define-read-only (calculate-optimal-start (deadline-block uint) (complexity uint) (buffer-percentage uint))
  (let
    (
      (current-block stacks-block-height)
      (required-blocks (calculate-required-blocks complexity buffer-percentage))
      (start-block (calculate-start-block deadline-block required-blocks current-block))
    )
    (ok { start-block: start-block, required-blocks: required-blocks })
  )
)

(define-read-only (get-success-rate (user principal))
  (match (map-get? user-performance { user: user })
    perf
      (let
        ((total (get total-deadlines perf))
         (met (get met-deadlines perf)))
        (if (> total u0)
          (ok (/ (* met u100) total))
          (ok u0)
        )
      )
    (ok u0)
  )
)

(define-read-only (is-deadline-owner (deadline-id uint) (user principal))
  (match (map-get? deadlines { deadline-id: deadline-id })
    deadline-data (ok (is-eq user (get owner deadline-data)))
    (err err-not-found)
  )
)

;; title: deadline-chicken-simulator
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

