;; title: wildlife-strike-reporter
;; version: 1.0.0
;; summary: Airport wildlife strike incident reporting and analysis system
;; description: Document strike incidents, submit FAA reports, analyze patterns, 
;; coordinate prevention measures, and improve airport safety

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_AIRPORT (err u104))

;; Damage severity levels
(define-constant DAMAGE_NONE u0)
(define-constant DAMAGE_MINOR u1)
(define-constant DAMAGE_SUBSTANTIAL u2)
(define-constant DAMAGE_DESTROYED u3)

;; Flight phase constants
(define-constant PHASE_PARKED u0)
(define-constant PHASE_TAXI u1)
(define-constant PHASE_TAKEOFF u2)
(define-constant PHASE_CLIMB u3)
(define-constant PHASE_APPROACH u4)
(define-constant PHASE_LANDING u5)

;; Wildlife size categories
(define-constant SIZE_SMALL u1)    ;; < 5 lbs
(define-constant SIZE_MEDIUM u2)   ;; 5-50 lbs
(define-constant SIZE_LARGE u3)    ;; > 50 lbs

;; Data Variables
(define-data-var incident-counter uint u0)
(define-data-var report-counter uint u0)
(define-data-var total-incidents uint u0)
(define-data-var total-damage-cost uint u0)

;; Data Maps

;; Strike Incident Records
(define-map strike-incidents
  { incident-id: uint }
  {
    airport-code: (string-ascii 4),
    reporter: principal,
    incident-date: uint,
    incident-time: (string-ascii 10),
    runway-id: (string-ascii 10),
    aircraft-type: (string-ascii 50),
    aircraft-operator: (string-ascii 100),
    flight-phase: uint,
    wildlife-species: (string-ascii 100),
    wildlife-size: uint,
    wildlife-count: uint,
    damage-severity: uint,
    damage-cost: uint,
    injuries: bool,
    flight-impact: bool,
    altitude-feet: uint,
    sky-condition: (string-ascii 50),
    report-timestamp: uint
  }
)

;; FAA Report Submissions
(define-map faa-reports
  { report-id: uint }
  {
    incident-id: uint,
    submitter: principal,
    report-date: uint,
    faa-form-number: (string-ascii 20),
    certified: bool,
    submission-timestamp: uint
  }
)

;; Airport Registration
(define-map registered-airports
  { airport-code: (string-ascii 4) }
  {
    airport-name: (string-ascii 100),
    location: (string-ascii 100),
    authorized-reporters: (list 20 principal),
    active: bool,
    registration-date: uint
  }
)

;; Wildlife Species Hazard Scores
(define-map species-hazard-data
  { species-name: (string-ascii 100) }
  {
    total-strikes: uint,
    total-damage: uint,
    hazard-score: uint,
    last-incident: uint
  }
)

;; Airport Strike Statistics
(define-map airport-statistics
  { airport-code: (string-ascii 4) }
  {
    total-strikes: uint,
    total-damage-cost: uint,
    high-risk-species: (list 10 (string-ascii 100)),
    last-incident-date: uint
  }
)

;; Prevention Measures Tracking
(define-map prevention-measures
  { measure-id: uint }
  {
    airport-code: (string-ascii 4),
    measure-type: (string-ascii 100),
    implementation-date: uint,
    target-species: (string-ascii 100),
    cost: uint,
    effectiveness-rating: uint,
    active: bool
  }
)

;; Authorized Personnel
(define-map authorized-reporters
  { reporter-id: principal }
  {
    name: (string-ascii 100),
    airport-code: (string-ascii 4),
    role: (string-ascii 50),
    authorized: bool,
    authorization-date: uint
  }
)

;; Public Functions

;; Register an airport for strike reporting
(define-public (register-airport 
    (airport-code (string-ascii 4))
    (airport-name (string-ascii 100))
    (location (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok (map-set registered-airports
      { airport-code: airport-code }
      {
        airport-name: airport-name,
        location: location,
        authorized-reporters: (list),
        active: true,
        registration-date: block-height
      }
    ))
  )
)

;; Authorize a person to report strikes
(define-public (authorize-reporter
    (reporter-id principal)
    (reporter-name (string-ascii 100))
    (airport-code (string-ascii 4))
    (role (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-airport-registered airport-code) ERR_INVALID_AIRPORT)
    (ok (map-set authorized-reporters
      { reporter-id: reporter-id }
      {
        name: reporter-name,
        airport-code: airport-code,
        role: role,
        authorized: true,
        authorization-date: block-height
      }
    ))
  )
)

;; Report a wildlife strike incident
(define-public (report-strike-incident
    (airport-code (string-ascii 4))
    (incident-date uint)
    (incident-time (string-ascii 10))
    (runway-id (string-ascii 10))
    (aircraft-type (string-ascii 50))
    (aircraft-operator (string-ascii 100))
    (flight-phase uint)
    (wildlife-species (string-ascii 100))
    (wildlife-size uint)
    (wildlife-count uint)
    (damage-severity uint)
    (damage-cost uint)
    (injuries bool)
    (flight-impact bool)
    (altitude-feet uint)
    (sky-condition (string-ascii 50)))
  (let
    (
      (new-incident-id (+ (var-get incident-counter) u1))
    )
    ;; Verify reporter is authorized
    (asserts! (is-reporter-authorized tx-sender airport-code) ERR_UNAUTHORIZED)
    
    ;; Validate airport is registered
    (asserts! (is-airport-registered airport-code) ERR_INVALID_AIRPORT)
    
    ;; Validate flight phase
    (asserts! (and (>= flight-phase PHASE_PARKED) (<= flight-phase PHASE_LANDING)) ERR_INVALID_DATA)
    
    ;; Validate damage severity
    (asserts! (and (>= damage-severity DAMAGE_NONE) (<= damage-severity DAMAGE_DESTROYED)) ERR_INVALID_DATA)
    
    ;; Store incident record
    (map-set strike-incidents
      { incident-id: new-incident-id }
      {
        airport-code: airport-code,
        reporter: tx-sender,
        incident-date: incident-date,
        incident-time: incident-time,
        runway-id: runway-id,
        aircraft-type: aircraft-type,
        aircraft-operator: aircraft-operator,
        flight-phase: flight-phase,
        wildlife-species: wildlife-species,
        wildlife-size: wildlife-size,
        wildlife-count: wildlife-count,
        damage-severity: damage-severity,
        damage-cost: damage-cost,
        injuries: injuries,
        flight-impact: flight-impact,
        altitude-feet: altitude-feet,
        sky-condition: sky-condition,
        report-timestamp: block-height
      }
    )
    
    ;; Update counters
    (var-set incident-counter new-incident-id)
    (var-set total-incidents (+ (var-get total-incidents) u1))
    (var-set total-damage-cost (+ (var-get total-damage-cost) damage-cost))
    
    ;; Update species hazard data
    (update-species-hazard wildlife-species damage-cost)
    
    ;; Update airport statistics
    (update-airport-stats airport-code damage-cost)
    
    (ok new-incident-id)
  )
)

;; Submit FAA report for an incident
(define-public (submit-faa-report
    (incident-id uint)
    (faa-form-number (string-ascii 20))
    (certified bool))
  (let
    (
      (new-report-id (+ (var-get report-counter) u1))
      (incident (map-get? strike-incidents { incident-id: incident-id }))
    )
    ;; Verify incident exists
    (asserts! (is-some incident) ERR_NOT_FOUND)
    
    ;; Verify reporter is authorized
    (asserts! (is-reporter-authorized tx-sender 
      (get airport-code (unwrap! incident ERR_NOT_FOUND))) ERR_UNAUTHORIZED)
    
    ;; Store FAA report
    (map-set faa-reports
      { report-id: new-report-id }
      {
        incident-id: incident-id,
        submitter: tx-sender,
        report-date: block-height,
        faa-form-number: faa-form-number,
        certified: certified,
        submission-timestamp: block-height
      }
    )
    
    (var-set report-counter new-report-id)
    
    (ok new-report-id)
  )
)

;; Record a prevention measure
(define-public (record-prevention-measure
    (airport-code (string-ascii 4))
    (measure-type (string-ascii 100))
    (target-species (string-ascii 100))
    (cost uint)
    (effectiveness-rating uint))
  (let
    (
      (measure-id (+ (var-get incident-counter) u1))
    )
    ;; Verify reporter authorization
    (asserts! (is-reporter-authorized tx-sender airport-code) ERR_UNAUTHORIZED)
    
    ;; Validate airport
    (asserts! (is-airport-registered airport-code) ERR_INVALID_AIRPORT)
    
    ;; Store prevention measure
    (map-set prevention-measures
      { measure-id: measure-id }
      {
        airport-code: airport-code,
        measure-type: measure-type,
        implementation-date: block-height,
        target-species: target-species,
        cost: cost,
        effectiveness-rating: effectiveness-rating,
        active: true
      }
    )
    
    (ok measure-id)
  )
)

;; Read-only Functions

;; Get strike incident by ID
(define-read-only (get-strike-incident (incident-id uint))
  (ok (map-get? strike-incidents { incident-id: incident-id }))
)

;; Get FAA report by ID
(define-read-only (get-faa-report (report-id uint))
  (ok (map-get? faa-reports { report-id: report-id }))
)

;; Get airport statistics
(define-read-only (get-airport-statistics (airport-code (string-ascii 4)))
  (ok (map-get? airport-statistics { airport-code: airport-code }))
)

;; Get species hazard data
(define-read-only (get-species-hazard (species-name (string-ascii 100)))
  (ok (map-get? species-hazard-data { species-name: species-name }))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-incidents: (var-get total-incidents),
    total-reports: (var-get report-counter),
    total-damage-cost: (var-get total-damage-cost)
  })
)

;; Check if airport is registered
(define-read-only (is-airport-registered (airport-code (string-ascii 4)))
  (default-to false
    (get active (map-get? registered-airports { airport-code: airport-code })))
)

;; Check if reporter is authorized
(define-read-only (is-reporter-authorized (reporter-id principal) (airport-code (string-ascii 4)))
  (match (map-get? authorized-reporters { reporter-id: reporter-id })
    reporter-data (and 
      (get authorized reporter-data)
      (is-eq (get airport-code reporter-data) airport-code))
    false
  )
)

;; Get prevention measure details
(define-read-only (get-prevention-measure (measure-id uint))
  (ok (map-get? prevention-measures { measure-id: measure-id }))
)

;; Calculate hazard score for severity and size
(define-read-only (calculate-hazard-score (damage-severity uint) (wildlife-size uint))
  (ok (* damage-severity wildlife-size))
)

;; Private Functions

;; Update species hazard tracking
(define-private (update-species-hazard (species-name (string-ascii 100)) (damage-cost uint))
  (let
    (
      (current-data (default-to 
        { total-strikes: u0, total-damage: u0, hazard-score: u0, last-incident: u0 }
        (map-get? species-hazard-data { species-name: species-name })))
      (new-strikes (+ (get total-strikes current-data) u1))
      (new-damage (+ (get total-damage current-data) damage-cost))
      (new-hazard-score (/ (* new-strikes new-damage) u100))
    )
    (map-set species-hazard-data
      { species-name: species-name }
      {
        total-strikes: new-strikes,
        total-damage: new-damage,
        hazard-score: new-hazard-score,
        last-incident: block-height
      }
    )
    true
  )
)

;; Update airport statistics
(define-private (update-airport-stats (airport-code (string-ascii 4)) (damage-cost uint))
  (let
    (
      (current-stats (default-to
        { total-strikes: u0, total-damage-cost: u0, high-risk-species: (list), last-incident-date: u0 }
        (map-get? airport-statistics { airport-code: airport-code })))
      (new-strikes (+ (get total-strikes current-stats) u1))
      (new-damage (+ (get total-damage-cost current-stats) damage-cost))
    )
    (map-set airport-statistics
      { airport-code: airport-code }
      {
        total-strikes: new-strikes,
        total-damage-cost: new-damage,
        high-risk-species: (get high-risk-species current-stats),
        last-incident-date: block-height
      }
    )
    true
  )
)

