;; Streak Smoothing Contract
;; Uses rolling averages to prevent all-or-nothing drop-offs in habit streaks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-streak-broken (err u104))

;; Window sizes for rolling averages
(define-constant window-short u7) ;; 7-day window
(define-constant window-medium u30) ;; 30-day window
(define-constant window-long u90) ;; 90-day window

;; Grace period configuration
(define-constant grace-period-blocks u144) ;; ~1 day in blocks
(define-constant min-performance-threshold u60) ;; 60% minimum to maintain streak

;; Streak bonus multipliers
(define-constant streak-bronze u10) ;; 10 day streak
(define-constant streak-silver u30) ;; 30 day streak
(define-constant streak-gold u90) ;; 90 day streak
(define-constant streak-platinum u365) ;; 365 day streak

;; Data Variables
(define-data-var next-streak-id uint u1)
(define-data-var total-active-streaks uint u0)

;; Data Maps
(define-map streaks
  { streak-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    start-block: uint,
    current-streak: uint,
    longest-streak: uint,
    last-update: uint,
    grace-remaining: uint,
    rolling-avg-short: uint,
    rolling-avg-medium: uint,
    rolling-avg-long: uint,
    total-completions: uint,
    active: bool
  }
)

(define-map daily-records
  { streak-id: uint, day: uint }
  {
    completions: uint,
    performance-score: uint,
    timestamp: uint,
    grace-used: bool
  }
)

(define-map streak-milestones
  { streak-id: uint, milestone: uint }
  {
    achieved-at: uint,
    milestone-type: (string-ascii 20)
  }
)

(define-map user-aggregate
  { owner: principal }
  {
    total-streaks: uint,
    active-streaks: uint,
    total-days-tracked: uint,
    avg-streak-length: uint,
    best-streak: uint
  }
)

;; Private Functions
(define-private (max-uint (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (calculate-day-number (block-num uint))
  (/ block-num u144)
)

(define-private (calculate-rolling-average (streak-id uint) (window-size uint))
  (let
    (
      (current-day (calculate-day-number stacks-block-height))
      (start-day (- current-day window-size))
    )
    (calculate-avg-for-window streak-id start-day current-day)
  )
)

(define-private (calculate-avg-for-window (streak-id uint) (start-day uint) (end-day uint))
  (let
    (
      (days-in-window (- end-day start-day))
    )
    (if (is-eq days-in-window u0)
        u0
        (let
          (
            (result (fold calculate-day-performance
                          (list start-day)
                          { total: u0, count: u0, streak-id: streak-id }))
          )
          (if (is-eq (get count result) u0)
              u0
              (/ (get total result) (get count result)))))
  )
)

(define-private (calculate-day-performance (day uint) (acc { total: uint, count: uint, streak-id: uint }))
  (match (map-get? daily-records { streak-id: (get streak-id acc), day: day })
    record
      {
        total: (+ (get total acc) (get performance-score record)),
        count: (+ (get count acc) u1),
        streak-id: (get streak-id acc)
      }
    acc
  )
)

(define-private (get-milestone-type (days uint))
  (if (>= days streak-platinum)
      "platinum"
      (if (>= days streak-gold)
          "gold"
          (if (>= days streak-silver)
              "silver"
              (if (>= days streak-bronze)
                  "bronze"
                  "none"))))
)

;; Read-Only Functions
(define-read-only (get-streak (streak-id uint))
  (map-get? streaks { streak-id: streak-id })
)

(define-read-only (get-daily-record (streak-id uint) (day uint))
  (map-get? daily-records { streak-id: streak-id, day: day })
)

(define-read-only (get-current-day)
  (ok (calculate-day-number stacks-block-height))
)

(define-read-only (get-milestone (streak-id uint) (milestone uint))
  (map-get? streak-milestones { streak-id: streak-id, milestone: milestone })
)

(define-read-only (get-user-aggregate-stats (user principal))
  (default-to
    {
      total-streaks: u0,
      active-streaks: u0,
      total-days-tracked: u0,
      avg-streak-length: u0,
      best-streak: u0
    }
    (map-get? user-aggregate { owner: user })
  )
)

(define-read-only (calculate-smoothed-streak (streak-id uint))
  (match (get-streak streak-id)
    streak
      (let
        (
          (short-avg (get rolling-avg-short streak))
          (medium-avg (get rolling-avg-medium streak))
          (long-avg (get rolling-avg-long streak))
          (weighted-avg (/ (+ (+ (* short-avg u50) (* medium-avg u30)) (* long-avg u20)) u100))
        )
        (ok weighted-avg)
      )
    err-not-found
  )
)

(define-read-only (is-streak-active (streak-id uint))
  (match (get-streak streak-id)
    streak
      (let
        (
          (blocks-since-update (- stacks-block-height (get last-update streak)))
          (has-grace (> (get grace-remaining streak) u0))
        )
        (ok (or (<= blocks-since-update grace-period-blocks) has-grace))
      )
    err-not-found
  )
)

;; Public Functions
(define-public (create-streak (name (string-ascii 64)))
  (let
    (
      (streak-id (var-get next-streak-id))
      (caller tx-sender)
    )
    ;; Create new streak
    (map-set streaks
      { streak-id: streak-id }
      {
        owner: caller,
        name: name,
        start-block: stacks-block-height,
        current-streak: u0,
        longest-streak: u0,
        last-update: stacks-block-height,
        grace-remaining: u3,
        rolling-avg-short: u0,
        rolling-avg-medium: u0,
        rolling-avg-long: u0,
        total-completions: u0,
        active: true
      }
    )
    
    ;; Update user aggregate
    (let
      (
        (user-stats (get-user-aggregate-stats caller))
      )
      (map-set user-aggregate
        { owner: caller }
        {
          total-streaks: (+ (get total-streaks user-stats) u1),
          active-streaks: (+ (get active-streaks user-stats) u1),
          total-days-tracked: (get total-days-tracked user-stats),
          avg-streak-length: (get avg-streak-length user-stats),
          best-streak: (get best-streak user-stats)
        }
      )
    )
    
    (var-set next-streak-id (+ streak-id u1))
    (var-set total-active-streaks (+ (var-get total-active-streaks) u1))
    
    (ok streak-id)
  )
)

(define-public (update-streak (streak-id uint) (completions uint) (performance-score uint))
  (let
    (
      (streak (unwrap! (get-streak streak-id) err-not-found))
      (current-day (calculate-day-number stacks-block-height))
    )
    (asserts! (is-eq (get owner streak) tx-sender) err-unauthorized)
    (asserts! (get active streak) err-unauthorized)
    (asserts! (<= performance-score u100) err-invalid-input)
    
    ;; Record daily performance
    (map-set daily-records
      { streak-id: streak-id, day: current-day }
      {
        completions: completions,
        performance-score: performance-score,
        timestamp: stacks-block-height,
        grace-used: false
      }
    )
    
    ;; Calculate new rolling averages
    (let
      (
        (new-short-avg (calculate-rolling-average streak-id window-short))
        (new-medium-avg (calculate-rolling-average streak-id window-medium))
        (new-long-avg (calculate-rolling-average streak-id window-long))
        (blocks-since-last (- stacks-block-height (get last-update streak)))
        (days-gap (calculate-day-number blocks-since-last))
        (streak-broken (> days-gap u1))
        (new-streak (if streak-broken
                        u1
                        (+ (get current-streak streak) u1)))
        (new-longest (max-uint (get longest-streak streak) new-streak))
        (grace-used (and streak-broken (> (get grace-remaining streak) u0)))
        (new-grace (if grace-used
                       (- (get grace-remaining streak) u1)
                       (get grace-remaining streak)))
      )
      
      ;; Update streak
      (map-set streaks
        { streak-id: streak-id }
        (merge streak
          {
            current-streak: new-streak,
            longest-streak: new-longest,
            last-update: stacks-block-height,
            grace-remaining: new-grace,
            rolling-avg-short: new-short-avg,
            rolling-avg-medium: new-medium-avg,
            rolling-avg-long: new-long-avg,
            total-completions: (+ (get total-completions streak) completions)
          }
        )
      )
      
      ;; Check for milestones
      (if (or (is-eq new-streak streak-bronze)
              (or (is-eq new-streak streak-silver)
                  (or (is-eq new-streak streak-gold)
                      (is-eq new-streak streak-platinum))))
          (map-set streak-milestones
            { streak-id: streak-id, milestone: new-streak }
            {
              achieved-at: stacks-block-height,
              milestone-type: (get-milestone-type new-streak)
            }
          )
          true
      )
      
      ;; Update user aggregate
      (let
        (
          (user-stats (get-user-aggregate-stats tx-sender))
        )
        (map-set user-aggregate
          { owner: tx-sender }
          (merge user-stats
            {
              total-days-tracked: (+ (get total-days-tracked user-stats) u1),
              best-streak: (max-uint (get best-streak user-stats) new-longest)
            }
          )
        )
      )
    )
    
    (ok true)
  )
)

(define-public (use-grace-period (streak-id uint))
  (let
    (
      (streak (unwrap! (get-streak streak-id) err-not-found))
    )
    (asserts! (is-eq (get owner streak) tx-sender) err-unauthorized)
    (asserts! (> (get grace-remaining streak) u0) err-invalid-input)
    
    (map-set streaks
      { streak-id: streak-id }
      (merge streak
        {
          grace-remaining: (- (get grace-remaining streak) u1),
          last-update: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

(define-public (reset-streak (streak-id uint))
  (let
    (
      (streak (unwrap! (get-streak streak-id) err-not-found))
    )
    (asserts! (is-eq (get owner streak) tx-sender) err-unauthorized)
    
    (map-set streaks
      { streak-id: streak-id }
      (merge streak
        {
          current-streak: u0,
          last-update: stacks-block-height,
          grace-remaining: u3
        }
      )
    )
    
    (ok true)
  )
)

(define-public (deactivate-streak (streak-id uint))
  (let
    (
      (streak (unwrap! (get-streak streak-id) err-not-found))
    )
    (asserts! (is-eq (get owner streak) tx-sender) err-unauthorized)
    
    (map-set streaks
      { streak-id: streak-id }
      (merge streak { active: false })
    )
    
    ;; Update user aggregate
    (let
      (
        (user-stats (get-user-aggregate-stats tx-sender))
      )
      (map-set user-aggregate
        { owner: tx-sender }
        (merge user-stats
          {
            active-streaks: (- (get active-streaks user-stats) u1)
          }
        )
      )
    )
    
    (var-set total-active-streaks (- (var-get total-active-streaks) u1))
    
    (ok true)
  )
)

(define-public (reactivate-streak (streak-id uint))
  (let
    (
      (streak (unwrap! (get-streak streak-id) err-not-found))
    )
    (asserts! (is-eq (get owner streak) tx-sender) err-unauthorized)
    (asserts! (not (get active streak)) err-invalid-input)
    
    (map-set streaks
      { streak-id: streak-id }
      (merge streak
        {
          active: true,
          last-update: stacks-block-height
        }
      )
    )
    
    ;; Update user aggregate
    (let
      (
        (user-stats (get-user-aggregate-stats tx-sender))
      )
      (map-set user-aggregate
        { owner: tx-sender }
        (merge user-stats
          {
            active-streaks: (+ (get active-streaks user-stats) u1)
          }
        )
      )
    )
    
    (var-set total-active-streaks (+ (var-get total-active-streaks) u1))
    
    (ok true)
  )
)


