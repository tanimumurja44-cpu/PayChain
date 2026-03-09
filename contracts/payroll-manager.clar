;; PayChain - On-Chain Payroll Management System
;; A comprehensive smart contract for managing employee salaries and payments

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-PAYMENT-TOO-SOON (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INACTIVE-EMPLOYEE (err u106))
(define-constant ERR-INVALID-ORGANIZATION (err u107))
(define-constant ERR-INVALID-INPUT (err u108))

;; Minimum payment interval (blocks) - approximately 1 month
(define-constant MIN-PAYMENT-INTERVAL u4320) ;; ~30 days in blocks

;; Data Maps
;; Employee profiles mapping
(define-map employees
  { employee-address: principal }
  {
    organization-id: uint,
    position: (string-ascii 50),
    monthly-salary: uint,
    start-date: uint,
    is-active: bool,
    total-paid: uint,
    last-payment-block: uint
  }
)

;; Organization data
(define-map organizations
  { organization-id: uint }
  {
    name: (string-ascii 100),
    admin: principal,
    total-employees: uint,
    total-payroll: uint,
    is-active: bool
  }
)

;; Payment history for audit trail
(define-map payment-history
  { payment-id: uint }
  {
    employee: principal,
    amount: uint,
    payment-date: uint,
    block-height: uint,
    payment-type: (string-ascii 20)
  }
)

;; HR personnel with employee management permissions
(define-map hr-personnel
  { hr-address: principal }
  {
    organization-id: uint,
    permissions: uint,
    is-active: bool
  }
)

;; Data Variables
(define-data-var next-organization-id uint u1)
(define-data-var next-payment-id uint u1)
(define-data-var contract-balance uint u0)

;; Private Functions

;; Check if caller is authorized for organization
(define-private (is-authorized (organization-id uint))
  (let ((org (unwrap! (map-get? organizations { organization-id: organization-id }) false)))
    (or 
      (is-eq tx-sender (get admin org))
      (is-eq tx-sender CONTRACT-OWNER)
      (match (map-get? hr-personnel { hr-address: tx-sender })
        hr-data (and 
                  (is-eq (get organization-id hr-data) organization-id)
                  (get is-active hr-data))
        false
      )
    )
  )
)

;; Validate employee data
(define-private (validate-employee-data (position (string-ascii 50)) (salary uint))
  (and 
    (> (len position) u0)
    (< (len position) u51)
    (> salary u0)
    (< salary u1000000000000) ;; 1M STX max salary
  )
)

;; Calculate payment eligibility
(define-private (can-process-payment (employee principal))
  (match (map-get? employees { employee-address: employee })
    employee-data 
      (and 
        (get is-active employee-data)
        (>= burn-block-height (+ (get last-payment-block employee-data) MIN-PAYMENT-INTERVAL))
      )
    false
  )
)

;; Public Functions

;; Create a new organization
(define-public (create-organization (name (string-ascii 100)))
  (let ((org-id (var-get next-organization-id)))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (< (len name) u101) ERR-INVALID-INPUT)
    
    (map-set organizations
      { organization-id: org-id }
      {
        name: name,
        admin: tx-sender,
        total-employees: u0,
        total-payroll: u0,
        is-active: true
      }
    )
    
    (var-set next-organization-id (+ org-id u1))
    (ok org-id)
  )
)

;; Register a new employee
(define-public (register-employee 
  (employee-address principal) 
  (organization-id uint)
  (position (string-ascii 50))
  (monthly-salary uint)
)
  (let ((org (unwrap! (map-get? organizations { organization-id: organization-id }) ERR-INVALID-ORGANIZATION)))
    
    ;; Authorization check
    (asserts! (is-authorized organization-id) ERR-UNAUTHORIZED)
    
    ;; Validate organization is active
    (asserts! (get is-active org) ERR-INVALID-ORGANIZATION)
    
    ;; Check employee doesn't already exist
    (asserts! (is-none (map-get? employees { employee-address: employee-address })) ERR-ALREADY-EXISTS)
    
    ;; Validate input data
    (asserts! (validate-employee-data position monthly-salary) ERR-INVALID-INPUT)
    
    ;; Register the employee
    (map-set employees
      { employee-address: employee-address }
      {
        organization-id: organization-id,
        position: position,
        monthly-salary: monthly-salary,
        start-date: burn-block-height,
        is-active: true,
        total-paid: u0,
        last-payment-block: u0
      }
    )
    
    ;; Update organization stats
    (map-set organizations
      { organization-id: organization-id }
      (merge org {
        total-employees: (+ (get total-employees org) u1),
        total-payroll: (+ (get total-payroll org) monthly-salary)
      })
    )
    
    (ok true)
  )
)

;; Update employee salary
(define-public (update-salary (employee-address principal) (new-salary uint))
  (let ((employee (unwrap! (map-get? employees { employee-address: employee-address }) ERR-NOT-FOUND)))
    
    ;; Authorization check
    (asserts! (is-authorized (get organization-id employee)) ERR-UNAUTHORIZED)
    
    ;; Validate new salary
    (asserts! (and (> new-salary u0) (< new-salary u1000000000000)) ERR-INVALID-AMOUNT)
    
    ;; Update organization total payroll
    (let ((org (unwrap! (map-get? organizations { organization-id: (get organization-id employee) }) ERR-INVALID-ORGANIZATION)))
      (map-set organizations
        { organization-id: (get organization-id employee) }
        (merge org {
          total-payroll: (+ (- (get total-payroll org) (get monthly-salary employee)) new-salary)
        })
      )
    )
    
    ;; Update employee salary
    (map-set employees
      { employee-address: employee-address }
      (merge employee { monthly-salary: new-salary })
    )
    
    (ok true)
  )
)

;; Process monthly salary payment
(define-public (process-payment (employee-address principal))
  (let ((employee (unwrap! (map-get? employees { employee-address: employee-address }) ERR-NOT-FOUND)))
    
    ;; Authorization check
    (asserts! (is-authorized (get organization-id employee)) ERR-UNAUTHORIZED)
    
    ;; Check employee is active
    (asserts! (get is-active employee) ERR-INACTIVE-EMPLOYEE)
    
    ;; Check payment eligibility
    (asserts! (can-process-payment employee-address) ERR-PAYMENT-TOO-SOON)
    
    ;; Check sufficient contract balance
    (asserts! (>= (var-get contract-balance) (get monthly-salary employee)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Process the payment
    (let ((payment-id (var-get next-payment-id)))
      
      ;; Record payment in history
      (map-set payment-history
        { payment-id: payment-id }
        {
          employee: employee-address,
          amount: (get monthly-salary employee),
          payment-date: burn-block-height,
          block-height: burn-block-height,
          payment-type: "salary"
        }
      )
      
      ;; Update employee payment info
      (map-set employees
        { employee-address: employee-address }
        (merge employee {
          total-paid: (+ (get total-paid employee) (get monthly-salary employee)),
          last-payment-block: burn-block-height
        })
      )
      
      ;; Update contract balance
      (var-set contract-balance (- (var-get contract-balance) (get monthly-salary employee)))
      (var-set next-payment-id (+ payment-id u1))
      
      (ok payment-id)
    )
  )
)

;; Deactivate employee
(define-public (deactivate-employee (employee-address principal))
  (let ((employee (unwrap! (map-get? employees { employee-address: employee-address }) ERR-NOT-FOUND)))
    
    ;; Authorization check
    (asserts! (is-authorized (get organization-id employee)) ERR-UNAUTHORIZED)
    
    ;; Update organization stats
    (let ((org (unwrap! (map-get? organizations { organization-id: (get organization-id employee) }) ERR-INVALID-ORGANIZATION)))
      (map-set organizations
        { organization-id: (get organization-id employee) }
        (merge org {
          total-employees: (- (get total-employees org) u1),
          total-payroll: (- (get total-payroll org) (get monthly-salary employee))
        })
      )
    )
    
    ;; Deactivate employee
    (map-set employees
      { employee-address: employee-address }
      (merge employee { is-active: false })
    )
    
    (ok true)
  )
)

;; Add HR personnel
(define-public (add-hr-personnel (hr-address principal) (organization-id uint) (permissions uint))
  (let ((org (unwrap! (map-get? organizations { organization-id: organization-id }) ERR-INVALID-ORGANIZATION)))
    
    ;; Only organization admin can add HR personnel
    (asserts! (is-eq tx-sender (get admin org)) ERR-UNAUTHORIZED)
    
    (map-set hr-personnel
      { hr-address: hr-address }
      {
        organization-id: organization-id,
        permissions: permissions,
        is-active: true
      }
    )
    
    (ok true)
  )
)

;; Fund the contract for payments
(define-public (fund-contract (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; Read-only Functions

;; Get employee information
(define-read-only (get-employee (employee-address principal))
  (map-get? employees { employee-address: employee-address })
)

;; Get organization information  
(define-read-only (get-organization (organization-id uint))
  (map-get? organizations { organization-id: organization-id })
)

;; Get payment history
(define-read-only (get-payment-record (payment-id uint))
  (map-get? payment-history { payment-id: payment-id })
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

;; Check if employee can receive payment
(define-read-only (check-payment-eligibility (employee-address principal))
  (can-process-payment employee-address)
)

;; Get HR personnel info
(define-read-only (get-hr-personnel (hr-address principal))
  (map-get? hr-personnel { hr-address: hr-address })
)

;; title: payroll-manager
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

