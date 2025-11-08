;; Risk Parity Planner Contract
;; Balances habits across cognitive load categories to prevent overconcentration

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-load (err u103))
(define-constant err-unauthorized (err u104))

;; Cognitive load categories
(define-constant load-low u1)
(define-constant load-medium u2)
(define-constant load-high u3)

;; Data Variables
(define-data-var next-habit-id uint u1)
(define-data-var total-habits uint u0)

;; Data Maps
(define-map habits
  { habit-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    cognitive-load: uint,
    difficulty-score: uint,
    created-at: uint,
    active: bool
  }
)

(define-map user-habits
  { owner: principal, habit-id: uint }
  { exists: bool }
)

(define-map load-distribution
  { owner: principal }
  {
    low-load-count: uint,
    medium-load-count: uint,
    high-load-count: uint,
    total-difficulty: uint
  }
)

(define-map habit-completions
  { habit-id: uint }
  {
    total-completions: uint,
    last-completion: uint,
    completion-rate: uint
  }
)

;; Private Functions
(define-private (max-uint (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (is-valid-load (load uint))
  (or (is-eq load load-low)
      (or (is-eq load load-medium)
          (is-eq load load-high)))
)

(define-private (get-load-weight (load uint))
  (if (is-eq load load-low)
      u1
      (if (is-eq load load-medium)
          u2
          u3))
)

(define-private (calculate-balance-score (low uint) (medium uint) (high uint))
  (let
    (
      (total (+ (+ low medium) high))
      (low-weight (* low u1))
      (medium-weight (* medium u2))
      (high-weight (* high u3))
      (total-weight (+ (+ low-weight medium-weight) high-weight))
    )
    (if (is-eq total u0)
        u0
        (/ (* total-weight u100) total))
  )
)

;; Read-Only Functions
(define-read-only (get-habit (habit-id uint))
  (map-get? habits { habit-id: habit-id })
)

(define-read-only (get-user-load-distribution (user principal))
  (default-to
    {
      low-load-count: u0,
      medium-load-count: u0,
      high-load-count: u0,
      total-difficulty: u0
    }
    (map-get? load-distribution { owner: user })
  )
)

(define-read-only (get-habit-stats (habit-id uint))
  (map-get? habit-completions { habit-id: habit-id })
)

(define-read-only (get-balance-score (user principal))
  (let
    (
      (dist (get-user-load-distribution user))
      (low (get low-load-count dist))
      (medium (get medium-load-count dist))
      (high (get high-load-count dist))
    )
    (ok (calculate-balance-score low medium high))
  )
)

(define-read-only (is-habit-owner (habit-id uint) (user principal))
  (match (get-habit habit-id)
    habit (is-eq (get owner habit) user)
    false
  )
)

(define-read-only (get-total-habits)
  (var-get total-habits)
)

(define-read-only (check-user-habit-exists (user principal) (habit-id uint))
  (default-to
    false
    (get exists (map-get? user-habits { owner: user, habit-id: habit-id }))
  )
)

;; Public Functions
(define-public (register-habit (name (string-ascii 64)) (cognitive-load uint) (difficulty-score uint))
  (let
    (
      (habit-id (var-get next-habit-id))
      (caller tx-sender)
    )
    (asserts! (is-valid-load cognitive-load) err-invalid-load)
    (asserts! (> difficulty-score u0) err-invalid-load)
    (asserts! (<= difficulty-score u100) err-invalid-load)
    
    ;; Create habit
    (map-set habits
      { habit-id: habit-id }
      {
        owner: caller,
        name: name,
        cognitive-load: cognitive-load,
        difficulty-score: difficulty-score,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    ;; Update user habits
    (map-set user-habits
      { owner: caller, habit-id: habit-id }
      { exists: true }
    )
    
    ;; Initialize completion stats
    (map-set habit-completions
      { habit-id: habit-id }
      {
        total-completions: u0,
        last-completion: u0,
        completion-rate: u0
      }
    )
    
    ;; Update load distribution
    (let
      (
        (current-dist (get-user-load-distribution caller))
        (new-low (if (is-eq cognitive-load load-low)
                     (+ (get low-load-count current-dist) u1)
                     (get low-load-count current-dist)))
        (new-medium (if (is-eq cognitive-load load-medium)
                        (+ (get medium-load-count current-dist) u1)
                        (get medium-load-count current-dist)))
        (new-high (if (is-eq cognitive-load load-high)
                      (+ (get high-load-count current-dist) u1)
                      (get high-load-count current-dist)))
      )
      (map-set load-distribution
        { owner: caller }
        {
          low-load-count: new-low,
          medium-load-count: new-medium,
          high-load-count: new-high,
          total-difficulty: (+ (get total-difficulty current-dist) difficulty-score)
        }
      )
    )
    
    ;; Increment counters
    (var-set next-habit-id (+ habit-id u1))
    (var-set total-habits (+ (var-get total-habits) u1))
    
    (ok habit-id)
  )
)

(define-public (update-habit-status (habit-id uint) (active bool))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    
    (map-set habits
      { habit-id: habit-id }
      (merge habit { active: active })
    )
    
    (ok true)
  )
)

(define-public (record-completion (habit-id uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
      (stats (unwrap! (get-habit-stats habit-id) err-not-found))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    (asserts! (get active habit) err-unauthorized)
    
    (map-set habit-completions
      { habit-id: habit-id }
      {
        total-completions: (+ (get total-completions stats) u1),
        last-completion: stacks-block-height,
        completion-rate: (/ (* (+ (get total-completions stats) u1) u100)
                           (max-uint u1 (- stacks-block-height (get created-at habit))))
      }
    )
    
    (ok true)
  )
)

(define-public (update-cognitive-load (habit-id uint) (new-load uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
      (old-load (get cognitive-load habit))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    (asserts! (is-valid-load new-load) err-invalid-load)
    
    ;; Update habit
    (map-set habits
      { habit-id: habit-id }
      (merge habit { cognitive-load: new-load })
    )
    
    ;; Update load distribution
    (let
      (
        (current-dist (get-user-load-distribution tx-sender))
        (removed-low (if (is-eq old-load load-low)
                         (- (get low-load-count current-dist) u1)
                         (get low-load-count current-dist)))
        (removed-medium (if (is-eq old-load load-medium)
                            (- (get medium-load-count current-dist) u1)
                            (get medium-load-count current-dist)))
        (removed-high (if (is-eq old-load load-high)
                          (- (get high-load-count current-dist) u1)
                          (get high-load-count current-dist)))
        (added-low (if (is-eq new-load load-low)
                       (+ removed-low u1)
                       removed-low))
        (added-medium (if (is-eq new-load load-medium)
                          (+ removed-medium u1)
                          removed-medium))
        (added-high (if (is-eq new-load load-high)
                        (+ removed-high u1)
                        removed-high))
      )
      (map-set load-distribution
        { owner: tx-sender }
        {
          low-load-count: added-low,
          medium-load-count: added-medium,
          high-load-count: added-high,
          total-difficulty: (get total-difficulty current-dist)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (delete-habit (habit-id uint))
  (let
    (
      (habit (unwrap! (get-habit habit-id) err-not-found))
      (load (get cognitive-load habit))
      (difficulty (get difficulty-score habit))
    )
    (asserts! (is-eq (get owner habit) tx-sender) err-unauthorized)
    
    ;; Update load distribution
    (let
      (
        (current-dist (get-user-load-distribution tx-sender))
        (new-low (if (is-eq load load-low)
                     (- (get low-load-count current-dist) u1)
                     (get low-load-count current-dist)))
        (new-medium (if (is-eq load load-medium)
                        (- (get medium-load-count current-dist) u1)
                        (get medium-load-count current-dist)))
        (new-high (if (is-eq load load-high)
                      (- (get high-load-count current-dist) u1)
                      (get high-load-count current-dist)))
      )
      (map-set load-distribution
        { owner: tx-sender }
        {
          low-load-count: new-low,
          medium-load-count: new-medium,
          high-load-count: new-high,
          total-difficulty: (- (get total-difficulty current-dist) difficulty)
        }
      )
    )
    
    ;; Deactivate habit (preserve history)
    (map-set habits
      { habit-id: habit-id }
      (merge habit { active: false })
    )
    
    (var-set total-habits (- (var-get total-habits) u1))
    
    (ok true)
  )
)

;; title: risk-parity-planner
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

