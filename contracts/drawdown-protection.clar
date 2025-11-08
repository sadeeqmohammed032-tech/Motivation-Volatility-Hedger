;; Drawdown Protection Contract
;; Automatically adjusts habit intensity requirements after detecting motivation slumps

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-protected (err u104))

;; Drawdown thresholds
(define-constant drawdown-threshold-minor u20) ;; 20% performance drop
(define-constant drawdown-threshold-major u40) ;; 40% performance drop
(define-constant drawdown-threshold-severe u60) ;; 60% performance drop

;; Intensity adjustment factors (percentage of original)
(define-constant intensity-minor u80) ;; 80% of original
(define-constant intensity-major u60) ;; 60% of original
(define-constant intensity-severe u40) ;; 40% of original

;; Recovery rate per block
(define-constant recovery-rate u1)

;; Data Variables
(define-data-var next-habit-id uint u1)
(define-data-var total-protected-habits uint u0)

;; Data Maps
(define-map protected-habits
  { habit-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    baseline-intensity: uint,
    current-intensity: uint,
    baseline-performance: uint,
    current-performance: uint,
    drawdown-level: uint,
    last-check: uint,
    active: bool,
    protection-enabled: bool
  }
)

(define-map performance-history
  { habit-id: uint, block: uint }
  {
    performance-score: uint,
    completions: uint,
    timestamp: uint
  }
)

(define-map drawdown-events
  { habit-id: uint, event-id: uint }
  {
    drawdown-percentage: uint,
    intensity-before: uint,
    intensity-after: uint,
    detected-at: uint,
    recovered-at: uint,
    recovered: bool
  }
)

(define-map user-stats
  { owner: principal }
  {
    total-habits: uint,
    total-drawdowns: uint,
    total-recoveries: uint,
    avg-recovery-time: uint
  }
)

;; Private Functions
(define-private (max-uint (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (min-uint (a uint) (b uint))
  (if (< a b) a b)
)

(define-private (calculate-drawdown (baseline uint) (current uint))
  (if (<= current baseline)
      (/ (* (- baseline current) u100) (max-uint baseline u1))
      u0)
)

(define-private (calculate-adjusted-intensity (baseline uint) (drawdown uint))
  (if (>= drawdown drawdown-threshold-severe)
      (/ (* baseline intensity-severe) u100)
      (if (>= drawdown drawdown-threshold-major)
          (/ (* baseline intensity-major) u100)
          (if (>= drawdown drawdown-threshold-minor)
              (/ (* baseline intensity-minor) u100)
              baseline)))
)

(define-private (get-drawdown-level (drawdown uint))
  (if (>= drawdown drawdown-threshold-severe)
      u3
      (if (>= drawdown drawdown-threshold-major)
          u2
          (if (>= drawdown drawdown-threshold-minor)
              u1
              u0)))
)

;; Read-Only Functions
(define-read-only (get-habit (habit-id uint))
  (map-get? protected-habits { habit-id: habit-id })
)

(define-read-only (get-performance-at-block (habit-id uint) (block-num uint))
  (map-get? performance-history { habit-id: habit-id, block: block-num })
)

(define-read-only (get-drawdown-event (habit-id uint) (event-id uint))
  (map-get? drawdown-events { habit-id: habit-id, event-id: event-id })
)

(define-read-only (get-user-statistics (user principal))
  (default-to
    {
      total-habits: u0,
      total-drawdowns: u0,
      total-recoveries: u0,
      avg-recovery-time: u0
    }
    (map-get? user-stats { owner: user })
  )
)

(define-read-only (calculate-current-drawdown (habit-id uint))
  (match (get-habit habit-id)
    habit
      (let
        (
          (baseline (get baseline-performance habit))
          (current (get current-performance habit))
        )
        (ok (calculate-drawdown baseline current))
      )
    err-not-found
  )
)

(define-read-only (is-in-drawdown (habit-id uint))
  (match (get-habit habit-id)
    habit
      (ok (> (get drawdown-level habit) u0))
    err-not-found
  )
)

(define-read-only (get-recommended-intensity (habit-id uint))
  (match (get-habit habit-id)
    habit
      (ok (get current-intensity habit))
    err-not-found
  )
)

;; Public Functions
(define-public (create-protected-habit (name (string-ascii 64)) (baseline-intensity uint) (baseline-performance uint))
  (let
    (
      (habit-id (var-get next-habit-id))
      (caller tx-sender)
    )
    (asserts! (> baseline-intensity u0) err-invalid-input)
    (asserts! (> baseline-performance u0) err-invalid-input)
    (asserts! (<= baseline-intensity u100) err-invalid-input)
    (asserts! (<= baseline-performance u100) err-invalid-input)
    
    ;; Create protected habit
    (map-set protected-habits
      { habit-id: habit-id }
      {
        owner: caller,
        name: name,
        baseline-intensity: baseline-intensity,
        current-intensity: baseline-intensity,
        baseline-performance: baseline-performance,
        current-performance: baseline-performance,
        drawdown-level: u0,
        last-check: stacks-block-height,
        active: true,
        protection-enabled: true
      }
    )
    
    ;; Initialize performance history
    (map-set performance-history
      { habit-id: habit-id, block: stacks-block-height }
      {
        performance-score: baseline-performance,
        completions: u0,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update user stats
    (let
      (
        (stats (get-user-statistics caller))
      )
      (map-set user-stats
        { owner: caller }
        {
          total-habits: (+ (get total-habits stats) u1),
          total-drawdowns: (get total-drawdowns stats),
          total-recoveries: (get total-recoveries stats),
          avg-recovery-time: (get avg-recovery-time stats)
        }
      )
    )
    
    (var-set next-habit-id (+ habit-id u1))
    (var-set total-protected-habits (+ (var-get total-protected-habits) u1))
    
    (ok habit-id)
  )
)

(define-public (update-performance (habit-id uint) (new-performance uint) (completions uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    (asserts! (get active habit) err-unauthorized)
    (asserts! (<= new-performance u100) err-invalid-input)
    
    ;; Record performance history
    (map-set performance-history
      { habit-id: habit-id, block: stacks-block-height }
      {
        performance-score: new-performance,
        completions: completions,
        timestamp: stacks-block-height
      }
    )
    
    ;; Calculate drawdown
    (let
      (
        (baseline (get baseline-performance habit))
        (drawdown-pct (calculate-drawdown baseline new-performance))
        (new-level (get-drawdown-level drawdown-pct))
        (old-level (get drawdown-level habit))
        (adjusted-intensity (calculate-adjusted-intensity (get baseline-intensity habit) drawdown-pct))
      )
      
      ;; Update habit with new performance and intensity
      (map-set protected-habits
        { habit-id: habit-id }
        (merge habit
          {
            current-performance: new-performance,
            current-intensity: adjusted-intensity,
            drawdown-level: new-level,
            last-check: stacks-block-height
          }
        )
      )
      
      ;; Log drawdown event if level changed
      (if (and (> new-level u0) (not (is-eq new-level old-level)))
          (let
            (
              (stats (get-user-statistics tx-sender))
              (event-id (get total-drawdowns stats))
            )
            (map-set drawdown-events
              { habit-id: habit-id, event-id: event-id }
              {
                drawdown-percentage: drawdown-pct,
                intensity-before: (get current-intensity habit),
                intensity-after: adjusted-intensity,
                detected-at: stacks-block-height,
                recovered-at: u0,
                recovered: false
              }
            )
            (map-set user-stats
              { owner: tx-sender }
              (merge stats { total-drawdowns: (+ (get total-drawdowns stats) u1) })
            )
          )
          true
      )
    )
    
    (ok true)
  )
)

(define-public (check-recovery (habit-id uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    
    (let
      (
        (baseline (get baseline-performance habit))
        (current (get current-performance habit))
        (blocks-passed (- stacks-block-height (get last-check habit)))
        (recovery-amount (* blocks-passed recovery-rate))
        (new-performance (min-uint baseline (+ current recovery-amount)))
        (new-drawdown (calculate-drawdown baseline new-performance))
        (new-level (get-drawdown-level new-drawdown))
        (new-intensity (calculate-adjusted-intensity (get baseline-intensity habit) new-drawdown))
      )
      
      (map-set protected-habits
        { habit-id: habit-id }
        (merge habit
          {
            current-performance: new-performance,
            current-intensity: new-intensity,
            drawdown-level: new-level,
            last-check: stacks-block-height
          }
        )
      )
      
      ;; Check if fully recovered
      (if (is-eq new-level u0)
          (let
            (
              (stats (get-user-statistics tx-sender))
            )
            (map-set user-stats
              { owner: tx-sender }
              (merge stats { total-recoveries: (+ (get total-recoveries stats) u1) })
            )
          )
          true
      )
      
      (ok new-performance)
    )
  )
)

(define-public (toggle-protection (habit-id uint) (enabled bool))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    
    (map-set protected-habits
      { habit-id: habit-id }
      (merge habit { protection-enabled: enabled })
    )
    
    (ok true)
  )
)

(define-public (reset-baseline (habit-id uint) (new-baseline uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    (asserts! (> new-baseline u0) err-invalid-input)
    (asserts! (<= new-baseline u100) err-invalid-input)
    
    (map-set protected-habits
      { habit-id: habit-id }
      (merge habit
        {
          baseline-performance: new-baseline,
          current-performance: new-baseline,
          drawdown-level: u0,
          current-intensity: (get baseline-intensity habit)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (deactivate-habit (habit-id uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    
    (map-set protected-habits
      { habit-id: habit-id }
      (merge habit { active: false })
    )
    
    (var-set total-protected-habits (- (var-get total-protected-habits) u1))
    
    (ok true)
  )
)

;; title: drawdown-protection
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

