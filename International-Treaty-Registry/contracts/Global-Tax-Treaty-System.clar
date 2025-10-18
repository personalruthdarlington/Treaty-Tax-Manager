;; International Tax Treaty Compliance Smart Contract
;; Manages bilateral tax treaties, withholding tax rates, and cross-border payment compliance
;; Provides automated tax calculation and certificate validation for international transactions

;; Authorization error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-INVALID-PRINCIPAL (err u413))

;; Country and treaty validation error codes
(define-constant ERR-INVALID-COUNTRY-CODE (err u402))
(define-constant ERR-TREATY-NOT-FOUND (err u403))
(define-constant ERR-INVALID-TREATY-ID (err u411))

;; Income and rate validation error codes
(define-constant ERR-INVALID-INCOME-TYPE (err u404))
(define-constant ERR-INVALID-WITHHOLDING-RATE (err u405))
(define-constant ERR-INVALID-AMOUNT (err u408))

;; Transaction and record error codes
(define-constant ERR-COMPLIANCE-RECORD-EXISTS (err u406))
(define-constant ERR-COMPLIANCE-RECORD-NOT-FOUND (err u407))

;; Certificate validation error codes
(define-constant ERR-CERTIFICATE-EXPIRED (err u409))
(define-constant ERR-CERTIFICATE-NOT-FOUND (err u410))
(define-constant ERR-INVALID-CERTIFICATE-TYPE (err u412))
(define-constant ERR-INVALID-CERTIFICATE-ID (err u414))

;; Withholding rate boundaries (expressed in basis points: 10000 = 100%)
(define-constant maximum-withholding-rate u10000)
(define-constant minimum-withholding-rate u0)

;; String length validation limits
(define-constant maximum-country-code-length u3)
(define-constant maximum-income-type-length u50)
(define-constant maximum-certificate-type-length u20)

;; Identifier range validation
(define-constant minimum-treaty-identifier u1)
(define-constant maximum-treaty-identifier u999999)
(define-constant minimum-certificate-identifier u1)
(define-constant maximum-certificate-identifier u999999)

;; Contract administrator principal
(define-constant contract-administrator tx-sender)

;; Bilateral tax treaty registry
;; Maps country pairs to treaty details including validity period and status
(define-map bilateral-tax-treaties
  {
    source-country: (string-ascii 3),
    destination-country: (string-ascii 3)
  }
  {
    treaty-identifier: uint,
    treaty-effective-date: uint,
    treaty-expiration-date: uint,
    treaty-status: (string-ascii 10)
  }
)

;; Tax withholding rate schedule
;; Maps treaty and income type combinations to applicable withholding rates
(define-map treaty-withholding-rates
  {
    treaty-identifier: uint,
    income-classification: (string-ascii 50)
  }
  {
    withholding-rate-basis-points: uint,
    rate-last-modified-block: uint,
    rate-modified-by-principal: principal
  }
)

;; Cross-border transaction compliance log
;; Records all processed transactions with calculated tax withholding
(define-map international-transaction-records
  {
    transaction-identifier: uint
  }
  {
    payment-originator: principal,
    payment-recipient: principal,
    originating-country: (string-ascii 3),
    recipient-country: (string-ascii 3),
    income-classification: (string-ascii 50),
    payment-gross-amount: uint,
    applied-withholding-rate: uint,
    calculated-tax-withheld: uint,
    payment-net-amount: uint,
    transaction-processed-block: uint,
    associated-certificate-id: (optional uint)
  }
)

;; Tax residency and treaty benefit certificates
;; Stores certificates that validate eligibility for reduced withholding rates
(define-map residency-tax-certificates
  {
    certificate-identifier: uint
  }
  {
    certificate-holder-principal: principal,
    residency-country-code: (string-ascii 3),
    certificate-classification: (string-ascii 20),
    certificate-issued-block: uint,
    certificate-expiration-block: uint,
    certificate-current-status: (string-ascii 10)
  }
)

;; Auto-incrementing identifier for new treaties
(define-data-var next-available-treaty-id uint u1)

;; Auto-incrementing identifier for new transactions
(define-data-var next-available-transaction-id uint u1)

;; Auto-incrementing identifier for new certificates
(define-data-var next-available-certificate-id uint u1)

;; Verifies caller is the contract administrator
(define-private (caller-is-administrator)
  (is-eq tx-sender contract-administrator)
)

;; Validates country code format and length
(define-private (country-code-is-valid (country-code (string-ascii 3)))
  (and 
    (> (len country-code) u0)
    (<= (len country-code) maximum-country-code-length)
    (is-eq (len (unwrap-panic (as-max-len? country-code u3))) (len country-code))
  )
)

;; Validates income type classification format and length
(define-private (income-type-is-valid (income-classification (string-ascii 50)))
  (and 
    (> (len income-classification) u0)
    (<= (len income-classification) maximum-income-type-length)
    (is-eq (len (unwrap-panic (as-max-len? income-classification u50))) (len income-classification))
  )
)

;; Validates withholding rate is within acceptable range
(define-private (withholding-rate-is-valid (rate-in-basis-points uint))
  (and 
    (>= rate-in-basis-points minimum-withholding-rate)
    (<= rate-in-basis-points maximum-withholding-rate)
  )
)

;; Validates monetary amount is positive
(define-private (amount-is-valid (monetary-amount uint))
  (> monetary-amount u0)
)

;; Validates treaty identifier is within acceptable range
(define-private (treaty-id-is-valid (treaty-identifier uint))
  (and 
    (>= treaty-identifier minimum-treaty-identifier)
    (<= treaty-identifier maximum-treaty-identifier)
  )
)

;; Validates certificate type format and length
(define-private (certificate-type-is-valid (certificate-classification (string-ascii 20)))
  (and 
    (> (len certificate-classification) u0)
    (<= (len certificate-classification) maximum-certificate-type-length)
    (is-eq (len (unwrap-panic (as-max-len? certificate-classification u20))) (len certificate-classification))
  )
)

;; Validates certificate identifier is within acceptable range
(define-private (certificate-id-is-valid (certificate-identifier uint))
  (and 
    (>= certificate-identifier minimum-certificate-identifier)
    (<= certificate-identifier maximum-certificate-identifier)
  )
)

;; Validates principal address is not null
(define-private (principal-is-valid (principal-address principal))
  (not (is-eq principal-address 'SP000000000000000000002Q6VF78))
)

;; Creates a new bilateral tax treaty between two countries
;; Only contract administrator can execute this function
(define-public (register-bilateral-tax-treaty 
  (source-country (string-ascii 3))
  (destination-country (string-ascii 3))
  (treaty-effective-date uint)
  (treaty-expiration-date uint))
  (let
    (
      (new-treaty-id (var-get next-available-treaty-id))
      (validated-source-country (unwrap! (as-max-len? source-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? destination-country u3) ERR-INVALID-COUNTRY-CODE))
    )
    (asserts! (caller-is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (country-code-is-valid source-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid destination-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (< treaty-effective-date treaty-expiration-date) ERR-INVALID-AMOUNT)
    
    (map-set bilateral-tax-treaties
      {source-country: validated-source-country, destination-country: validated-destination-country}
      {
        treaty-identifier: new-treaty-id,
        treaty-effective-date: treaty-effective-date,
        treaty-expiration-date: treaty-expiration-date,
        treaty-status: "active"
      }
    )
    
    (var-set next-available-treaty-id (+ new-treaty-id u1))
    (ok new-treaty-id)
  )
)

;; Updates the status of an existing tax treaty
;; Only contract administrator can execute this function
(define-public (modify-treaty-status 
  (source-country (string-ascii 3))
  (destination-country (string-ascii 3))
  (updated-status (string-ascii 10)))
  (let
    (
      (validated-source-country (unwrap! (as-max-len? source-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? destination-country u3) ERR-INVALID-COUNTRY-CODE))
      (existing-treaty (map-get? bilateral-tax-treaties {source-country: validated-source-country, destination-country: validated-destination-country}))
    )
    (asserts! (caller-is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (country-code-is-valid source-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid destination-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (is-some existing-treaty) ERR-TREATY-NOT-FOUND)
    
    (map-set bilateral-tax-treaties
      {source-country: validated-source-country, destination-country: validated-destination-country}
      (merge (unwrap-panic existing-treaty) {treaty-status: updated-status})
    )
    (ok true)
  )
)

;; Establishes or updates withholding rate for specific treaty and income type
;; Only contract administrator can execute this function
(define-public (configure-withholding-rate 
  (treaty-identifier uint)
  (income-classification (string-ascii 50))
  (rate-in-basis-points uint))
  (let
    (
      (validated-income-type (unwrap! (as-max-len? income-classification u50) ERR-INVALID-INCOME-TYPE))
    )
    (asserts! (caller-is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (treaty-id-is-valid treaty-identifier) ERR-INVALID-TREATY-ID)
    (asserts! (income-type-is-valid income-classification) ERR-INVALID-INCOME-TYPE)
    (asserts! (withholding-rate-is-valid rate-in-basis-points) ERR-INVALID-WITHHOLDING-RATE)
    
    (map-set treaty-withholding-rates
      {treaty-identifier: treaty-identifier, income-classification: validated-income-type}
      {
        withholding-rate-basis-points: rate-in-basis-points,
        rate-last-modified-block: block-height,
        rate-modified-by-principal: tx-sender
      }
    )
    (ok true)
  )
)

;; Retrieves the withholding rate for a specific treaty and income type
(define-read-only (fetch-withholding-rate (treaty-identifier uint) (income-classification (string-ascii 50)))
  (let
    (
      (validated-income-type (unwrap! (as-max-len? income-classification u50) ERR-INVALID-INCOME-TYPE))
    )
    (asserts! (treaty-id-is-valid treaty-identifier) ERR-INVALID-TREATY-ID)
    (asserts! (income-type-is-valid income-classification) ERR-INVALID-INCOME-TYPE)
    (ok (map-get? treaty-withholding-rates {treaty-identifier: treaty-identifier, income-classification: validated-income-type}))
  )
)

;; Issues a new tax residency certificate for treaty benefits
;; Only contract administrator can execute this function
(define-public (grant-residency-certificate 
  (certificate-holder principal)
  (residency-country (string-ascii 3))
  (certificate-classification (string-ascii 20))
  (certificate-expiration-block uint))
  (let
    (
      (new-certificate-id (var-get next-available-certificate-id))
      (validated-country (unwrap! (as-max-len? residency-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-certificate-type (unwrap! (as-max-len? certificate-classification u20) ERR-INVALID-CERTIFICATE-TYPE))
    )
    (asserts! (caller-is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (principal-is-valid certificate-holder) ERR-INVALID-PRINCIPAL)
    (asserts! (country-code-is-valid residency-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (certificate-type-is-valid certificate-classification) ERR-INVALID-CERTIFICATE-TYPE)
    (asserts! (> certificate-expiration-block block-height) ERR-CERTIFICATE-EXPIRED)
    
    (map-set residency-tax-certificates
      {certificate-identifier: new-certificate-id}
      {
        certificate-holder-principal: certificate-holder,
        residency-country-code: validated-country,
        certificate-classification: validated-certificate-type,
        certificate-issued-block: block-height,
        certificate-expiration-block: certificate-expiration-block,
        certificate-current-status: "active"
      }
    )
    
    (var-set next-available-certificate-id (+ new-certificate-id u1))
    (ok new-certificate-id)
  )
)

;; Revokes an existing tax residency certificate
;; Only contract administrator can execute this function
(define-public (cancel-residency-certificate (certificate-identifier uint))
  (let
    (
      (existing-certificate (map-get? residency-tax-certificates {certificate-identifier: certificate-identifier}))
    )
    (asserts! (caller-is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (certificate-id-is-valid certificate-identifier) ERR-INVALID-CERTIFICATE-ID)
    (asserts! (is-some existing-certificate) ERR-CERTIFICATE-NOT-FOUND)
    
    (map-set residency-tax-certificates
      {certificate-identifier: certificate-identifier}
      (merge (unwrap-panic existing-certificate) {certificate-current-status: "revoked"})
    )
    (ok true)
  )
)

;; Computes withholding tax amount based on gross payment and rate
(define-private (compute-tax-withholding (gross-payment uint) (rate-basis-points uint))
  (/ (* gross-payment rate-basis-points) u10000)
)

;; Locates treaty identifier for a country pair
(define-private (locate-treaty-identifier (source-country (string-ascii 3)) (destination-country (string-ascii 3)))
  (let
    (
      (validated-source-country (unwrap! (as-max-len? source-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? destination-country u3) ERR-INVALID-COUNTRY-CODE))
    )
    (asserts! (country-code-is-valid source-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid destination-country) ERR-INVALID-COUNTRY-CODE)
    (ok (match (map-get? bilateral-tax-treaties {source-country: validated-source-country, destination-country: validated-destination-country})
      located-treaty (some (get treaty-identifier located-treaty))
      none
    ))
  )
)

;; Processes a cross-border payment with automatic tax withholding
;; Validates treaty, certificate, and calculates net payment after withholding
(define-public (execute-compliant-transaction 
  (payment-recipient principal)
  (originating-country (string-ascii 3))
  (recipient-country (string-ascii 3))
  (income-classification (string-ascii 50))
  (gross-payment-amount uint)
  (certificate-identifier (optional uint)))
  (let
    (
      (new-transaction-id (var-get next-available-transaction-id))
      (validated-source-country (unwrap! (as-max-len? originating-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? recipient-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-income-type (unwrap! (as-max-len? income-classification u50) ERR-INVALID-INCOME-TYPE))
      (located-treaty-id-result (unwrap! (locate-treaty-identifier originating-country recipient-country) ERR-TREATY-NOT-FOUND))
      (applicable-treaty-id (unwrap! located-treaty-id-result ERR-TREATY-NOT-FOUND))
      (rate-lookup-result (unwrap! (fetch-withholding-rate applicable-treaty-id income-classification) ERR-INVALID-INCOME-TYPE))
      (rate-details (unwrap! rate-lookup-result ERR-INVALID-INCOME-TYPE))
      (applicable-withholding-rate (get withholding-rate-basis-points rate-details))
      (computed-tax-withheld (compute-tax-withholding gross-payment-amount applicable-withholding-rate))
      (net-payment-amount (- gross-payment-amount computed-tax-withheld))
      (validated-certificate-id (match certificate-identifier
        provided-cert-id (begin
          (asserts! (certificate-id-is-valid provided-cert-id) ERR-INVALID-CERTIFICATE-ID)
          (some provided-cert-id)
        )
        none
      ))
    )
    (asserts! (principal-is-valid payment-recipient) ERR-INVALID-PRINCIPAL)
    (asserts! (country-code-is-valid originating-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid recipient-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (income-type-is-valid income-classification) ERR-INVALID-INCOME-TYPE)
    (asserts! (amount-is-valid gross-payment-amount) ERR-INVALID-AMOUNT)
    
    (match validated-certificate-id
      provided-cert-id (let
        (
          (certificate-record (unwrap! (map-get? residency-tax-certificates {certificate-identifier: provided-cert-id}) ERR-CERTIFICATE-NOT-FOUND))
        )
        (asserts! (is-eq (get certificate-holder-principal certificate-record) payment-recipient) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> (get certificate-expiration-block certificate-record) block-height) ERR-CERTIFICATE-EXPIRED)
        (asserts! (is-eq (get certificate-current-status certificate-record) "active") ERR-CERTIFICATE-EXPIRED)
        true
      )
      true
    )
    
    (map-set international-transaction-records
      {transaction-identifier: new-transaction-id}
      {
        payment-originator: tx-sender,
        payment-recipient: payment-recipient,
        originating-country: validated-source-country,
        recipient-country: validated-destination-country,
        income-classification: validated-income-type,
        payment-gross-amount: gross-payment-amount,
        applied-withholding-rate: applicable-withholding-rate,
        calculated-tax-withheld: computed-tax-withheld,
        payment-net-amount: net-payment-amount,
        transaction-processed-block: block-height,
        associated-certificate-id: validated-certificate-id
      }
    )
    
    (var-set next-available-transaction-id (+ new-transaction-id u1))
    (ok {
      transaction-identifier: new-transaction-id,
      calculated-tax-withheld: computed-tax-withheld,
      payment-net-amount: net-payment-amount
    })
  )
)

;; Retrieves treaty details for a country pair
(define-read-only (fetch-treaty-details (source-country (string-ascii 3)) (destination-country (string-ascii 3)))
  (let
    (
      (validated-source-country (unwrap! (as-max-len? source-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? destination-country u3) ERR-INVALID-COUNTRY-CODE))
    )
    (asserts! (country-code-is-valid source-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid destination-country) ERR-INVALID-COUNTRY-CODE)
    (ok (map-get? bilateral-tax-treaties {source-country: validated-source-country, destination-country: validated-destination-country}))
  )
)

;; Retrieves compliance record for a specific transaction
(define-read-only (fetch-transaction-record (transaction-identifier uint))
  (ok (map-get? international-transaction-records {transaction-identifier: transaction-identifier}))
)

;; Retrieves certificate details by identifier
(define-read-only (fetch-certificate-details (certificate-identifier uint))
  (begin
    (asserts! (certificate-id-is-valid certificate-identifier) ERR-INVALID-CERTIFICATE-ID)
    (ok (map-get? residency-tax-certificates {certificate-identifier: certificate-identifier}))
  )
)

;; Retrieves contract metadata and current state
(define-read-only (fetch-contract-metadata)
  (ok {
    next-available-treaty-id: (var-get next-available-treaty-id),
    next-available-transaction-id: (var-get next-available-transaction-id),
    next-available-certificate-id: (var-get next-available-certificate-id),
    contract-administrator: contract-administrator
  })
)

;; Validates compliance requirements before processing transaction
;; Checks treaty existence, rate availability, and certificate validity
(define-read-only (verify-compliance-prerequisites 
  (source-country (string-ascii 3))
  (destination-country (string-ascii 3))
  (income-classification (string-ascii 50))
  (certificate-identifier (optional uint)))
  (let
    (
      (validated-source-country (unwrap! (as-max-len? source-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-destination-country (unwrap! (as-max-len? destination-country u3) ERR-INVALID-COUNTRY-CODE))
      (validated-income-type (unwrap! (as-max-len? income-classification u50) ERR-INVALID-INCOME-TYPE))
      (located-treaty-id-result (unwrap! (locate-treaty-identifier source-country destination-country) ERR-TREATY-NOT-FOUND))
    )
    (asserts! (country-code-is-valid source-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (country-code-is-valid destination-country) ERR-INVALID-COUNTRY-CODE)
    (asserts! (income-type-is-valid income-classification) ERR-INVALID-INCOME-TYPE)
    
    (match certificate-identifier
      provided-cert-id (asserts! (certificate-id-is-valid provided-cert-id) ERR-INVALID-CERTIFICATE-ID)
      true
    )
    
    (match located-treaty-id-result
      applicable-treaty-id (let
        (
          (rate-lookup-result (unwrap! (fetch-withholding-rate applicable-treaty-id income-classification) ERR-INVALID-INCOME-TYPE))
          (rate-details rate-lookup-result)
          (certificate-validity (match certificate-identifier
            provided-cert-id (match (map-get? residency-tax-certificates {certificate-identifier: provided-cert-id})
              certificate-record (and
                (> (get certificate-expiration-block certificate-record) block-height)
                (is-eq (get certificate-current-status certificate-record) "active")
              )
              false
            )
            true
          ))
        )
        (ok {
          treaty-exists: true,
          rate-available: (is-some rate-details),
          certificate-valid: certificate-validity,
          recommended-rate: (match rate-details
            found-rate (some (get withholding-rate-basis-points found-rate))
            none
          )
        })
      )
      (ok {
        treaty-exists: false,
        rate-available: false,
        certificate-valid: false,
        recommended-rate: none
      })
    )
  )
)