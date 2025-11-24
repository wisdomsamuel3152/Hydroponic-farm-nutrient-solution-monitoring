;; Hydroponic Nutrient Manager Smart Contract
;; Manages nutrient solution monitoring, pH tracking, plant growth, and environmental conditions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-ph (err u102))
(define-constant err-invalid-ec (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-stage (err u105))
(define-constant err-duplicate-entry (err u106))

;; Data Variables
(define-data-var reading-counter uint u0)
(define-data-var plant-counter uint u0)
(define-data-var farm-counter uint u0)

;; Data Maps

;; Farm registration
(define-map farms
  { farm-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    location: (string-ascii 100),
    active: bool,
    registered-at: uint
  }
)

;; pH and EC readings
(define-map nutrient-readings
  { reading-id: uint }
  {
    farm-id: uint,
    ph-level: uint,  ;; Stored as ph * 100 (e.g., 6.5 = 650)
    ec-level: uint,  ;; Electrical conductivity in microsiemens
    temperature: uint,  ;; In celsius * 10
    dissolved-oxygen: uint,  ;; In mg/L * 10
    timestamp: uint,
    recorded-by: principal
  }
)

;; Plant tracking
(define-map plants
  { plant-id: uint }
  {
    farm-id: uint,
    variety: (string-ascii 50),
    growth-stage: (string-ascii 20),  ;; seedling, vegetative, flowering, harvest
    planted-date: uint,
    height: uint,  ;; In cm
    health-status: (string-ascii 20),  ;; excellent, good, fair, poor
    last-updated: uint
  }
)

;; Environmental readings
(define-map environmental-data
  { reading-id: uint, farm-id: uint }
  {
    air-temperature: uint,  ;; Celsius * 10
    humidity: uint,  ;; Percentage
    light-intensity: uint,  ;; PAR value
    water-temperature: uint,  ;; Celsius * 10
    timestamp: uint
  }
)

;; Nutrient adjustments log
(define-map nutrient-adjustments
  { farm-id: uint, adjustment-id: uint }
  {
    nutrient-type: (string-ascii 50),
    amount-added: uint,  ;; In ml or grams
    reason: (string-ascii 100),
    adjusted-by: principal,
    timestamp: uint
  }
)

;; Harvest records
(define-map harvests
  { plant-id: uint, harvest-id: uint }
  {
    yield-amount: uint,  ;; In grams
    quality-grade: (string-ascii 20),
    harvest-date: uint,
    notes: (string-ascii 200)
  }
)

;; Private Functions

(define-private (is-farm-owner (farm-id uint) (caller principal))
  (match (map-get? farms { farm-id: farm-id })
    farm (is-eq (get owner farm) caller)
    false
  )
)

;; Public Functions

;; Register a new hydroponic farm
(define-public (register-farm (name (string-ascii 100)) (location (string-ascii 100)))
  (let
    (
      (new-farm-id (+ (var-get farm-counter) u1))
    )
    (map-set farms
      { farm-id: new-farm-id }
      {
        owner: tx-sender,
        name: name,
        location: location,
        active: true,
        registered-at: block-height
      }
    )
    (var-set farm-counter new-farm-id)
    (ok new-farm-id)
  )
)

;; Record nutrient solution reading
(define-public (record-nutrient-reading 
    (farm-id uint)
    (ph-level uint)
    (ec-level uint)
    (temperature uint)
    (dissolved-oxygen uint))
  (begin
    (asserts! (is-farm-owner farm-id tx-sender) err-unauthorized)
    (asserts! (and (>= ph-level u400) (<= ph-level u800)) err-invalid-ph)  ;; pH 4.0-8.0
    (asserts! (<= ec-level u5000) err-invalid-ec)  ;; Max EC 5000 uS
    (let
      (
        (new-reading-id (+ (var-get reading-counter) u1))
      )
      (map-set nutrient-readings
        { reading-id: new-reading-id }
        {
          farm-id: farm-id,
          ph-level: ph-level,
          ec-level: ec-level,
          temperature: temperature,
          dissolved-oxygen: dissolved-oxygen,
          timestamp: block-height,
          recorded-by: tx-sender
        }
      )
      (var-set reading-counter new-reading-id)
      (ok new-reading-id)
    )
  )
)

;; Add a new plant to tracking system
(define-public (add-plant
    (farm-id uint)
    (variety (string-ascii 50))
    (growth-stage (string-ascii 20))
    (height uint))
  (begin
    (asserts! (is-farm-owner farm-id tx-sender) err-unauthorized)
    (let
      (
        (new-plant-id (+ (var-get plant-counter) u1))
      )
      (map-set plants
        { plant-id: new-plant-id }
        {
          farm-id: farm-id,
          variety: variety,
          growth-stage: growth-stage,
          planted-date: block-height,
          height: height,
          health-status: "excellent",
          last-updated: block-height
        }
      )
      (var-set plant-counter new-plant-id)
      (ok new-plant-id)
    )
  )
)

;; Update plant growth information
(define-public (update-plant-growth
    (plant-id uint)
    (growth-stage (string-ascii 20))
    (height uint)
    (health-status (string-ascii 20)))
  (match (map-get? plants { plant-id: plant-id })
    plant
    (begin
      (asserts! (is-farm-owner (get farm-id plant) tx-sender) err-unauthorized)
      (map-set plants
        { plant-id: plant-id }
        (merge plant {
          growth-stage: growth-stage,
          height: height,
          health-status: health-status,
          last-updated: block-height
        })
      )
      (ok true)
    )
    err-not-found
  )
)

;; Record environmental conditions
(define-public (record-environmental-data
    (farm-id uint)
    (air-temp uint)
    (humidity uint)
    (light-intensity uint)
    (water-temp uint))
  (begin
    (asserts! (is-farm-owner farm-id tx-sender) err-unauthorized)
    (let
      (
        (reading-id (var-get reading-counter))
      )
      (map-set environmental-data
        { reading-id: reading-id, farm-id: farm-id }
        {
          air-temperature: air-temp,
          humidity: humidity,
          light-intensity: light-intensity,
          water-temperature: water-temp,
          timestamp: block-height
        }
      )
      (ok reading-id)
    )
  )
)

;; Log nutrient adjustment
(define-public (log-nutrient-adjustment
    (farm-id uint)
    (adjustment-id uint)
    (nutrient-type (string-ascii 50))
    (amount uint)
    (reason (string-ascii 100)))
  (begin
    (asserts! (is-farm-owner farm-id tx-sender) err-unauthorized)
    (map-set nutrient-adjustments
      { farm-id: farm-id, adjustment-id: adjustment-id }
      {
        nutrient-type: nutrient-type,
        amount-added: amount,
        reason: reason,
        adjusted-by: tx-sender,
        timestamp: block-height
      }
    )
    (ok true)
  )
)

;; Record harvest
(define-public (record-harvest
    (plant-id uint)
    (harvest-id uint)
    (yield-amount uint)
    (quality-grade (string-ascii 20))
    (notes (string-ascii 200)))
  (match (map-get? plants { plant-id: plant-id })
    plant
    (begin
      (asserts! (is-farm-owner (get farm-id plant) tx-sender) err-unauthorized)
      (map-set harvests
        { plant-id: plant-id, harvest-id: harvest-id }
        {
          yield-amount: yield-amount,
          quality-grade: quality-grade,
          harvest-date: block-height,
          notes: notes
        }
      )
      (ok true)
    )
    err-not-found
  )
)

;; Deactivate farm
(define-public (deactivate-farm (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm
    (begin
      (asserts! (is-eq (get owner farm) tx-sender) err-unauthorized)
      (map-set farms
        { farm-id: farm-id }
        (merge farm { active: false })
      )
      (ok true)
    )
    err-not-found
  )
)

;; Read-only Functions

(define-read-only (get-farm (farm-id uint))
  (map-get? farms { farm-id: farm-id })
)

(define-read-only (get-nutrient-reading (reading-id uint))
  (map-get? nutrient-readings { reading-id: reading-id })
)

(define-read-only (get-plant (plant-id uint))
  (map-get? plants { plant-id: plant-id })
)

(define-read-only (get-environmental-data (reading-id uint) (farm-id uint))
  (map-get? environmental-data { reading-id: reading-id, farm-id: farm-id })
)

(define-read-only (get-harvest (plant-id uint) (harvest-id uint))
  (map-get? harvests { plant-id: plant-id, harvest-id: harvest-id })
)

(define-read-only (get-reading-counter)
  (ok (var-get reading-counter))
)

(define-read-only (get-plant-counter)
  (ok (var-get plant-counter))
)

(define-read-only (get-farm-counter)
  (ok (var-get farm-counter))
)


;; title: hydroponic-nutrient-manager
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

