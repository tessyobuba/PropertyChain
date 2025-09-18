;; PropertyChain - A blockchain-based real estate tokenization platform
;; Facilitates secure digital property ownership transfers with verification protocols

;; Define the data storage for real estate assets
(define-map real-estate-assets
  { asset-id: (string-ascii 36) }
  {
    current-holder: principal,
    asset-metadata: (string-utf8 500),
    market-value: uint,
    listed-for-sale: bool,
    sale-price: uint,
    registered-block: uint,
    latest-transfer-block: uint
  }
)

;; Map to track certified validators who can verify asset transfers
(define-map certified-validators
  { validator: principal }
  { active-status: bool, operating-region: (string-ascii 50) }
)

;; Map to track pending transactions in holding
(define-map holding-transactions
  { asset-id: (string-ascii 36) }
  {
    purchaser: principal,
    vendor: principal,
    transaction-amount: uint,
    validator-confirmed: bool,
    purchaser-confirmed: bool,
    vendor-confirmed: bool,
    deadline-height: uint
  }
)

;; Define platform administrator who can authorize validators
(define-data-var platform-admin principal tx-sender)

;; Error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-ASSET-NOT-EXISTS (err u101))
(define-constant ERR-ASSET-ALREADY-EXISTS (err u102))
(define-constant ERR-NOT-ASSET-HOLDER (err u103))
(define-constant ERR-ASSET-NOT-LISTED (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-TRANSACTION-NOT-EXISTS (err u106))
(define-constant ERR-TRANSACTION-DEADLINE-PASSED (err u107))
(define-constant ERR-VALIDATOR-ALREADY-EXISTS (err u108))
(define-constant ERR-VALIDATOR-NOT_EXISTS (err u109))
(define-constant ERR-TRANSACTION-NOT_COMPLETE (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-TRANSACTION-EXISTS (err u112))
(define-constant ERR-NOT-EXPIRED (err u113))

;; Input validation functions
(define-private (is-valid-asset-id (asset-id (string-ascii 36)))
  (> (len asset-id) u0)
)

(define-private (is-valid-metadata (metadata (string-utf8 500)))
  (> (len metadata) u0)
)

(define-private (is-valid-region (region (string-ascii 50)))
  (> (len region) u0)
)

;; Check if caller is platform administrator
(define-private (is-platform-admin)
  (is-eq tx-sender (var-get platform-admin))
)

;; Function to register a new real estate asset
(define-public (register-asset (asset-id (string-ascii 36)) (asset-metadata (string-utf8 500)) (market-value uint))
  (let ((sanitized-asset-id asset-id)
        (sanitized-metadata asset-metadata)
        (sanitized-value market-value))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (if (not (is-valid-metadata sanitized-metadata))
        ERR-INVALID-INPUT
        (let ((existing-asset (map-get? real-estate-assets { asset-id: sanitized-asset-id })))
          (if (is-some existing-asset)
            ERR-ASSET-ALREADY-EXISTS
            (begin
              (map-set real-estate-assets
                { asset-id: sanitized-asset-id }
                {
                  current-holder: tx-sender,
                  asset-metadata: sanitized-metadata,
                  market-value: sanitized-value,
                  listed-for-sale: false,
                  sale-price: u0,
                  registered-block: block-height,
                  latest-transfer-block: block-height
                }
              )
              (ok true)
            )
          )
        )
      )
    )
  )
)

;; Function to update asset metadata (only by current holder)
(define-public (update-asset-metadata (asset-id (string-ascii 36)) (asset-metadata (string-utf8 500)) (market-value uint))
  (let ((sanitized-asset-id asset-id)
        (sanitized-metadata asset-metadata)
        (sanitized-value market-value))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (if (not (is-valid-metadata sanitized-metadata))
        ERR-INVALID-INPUT
        (let ((asset (map-get? real-estate-assets { asset-id: sanitized-asset-id })))
          (if (is-none asset)
            ERR-ASSET-NOT-EXISTS
            (if (is-eq tx-sender (get current-holder (unwrap-panic asset)))
              (begin
                (map-set real-estate-assets
                  { asset-id: sanitized-asset-id }
                  (merge (unwrap-panic asset) { asset-metadata: sanitized-metadata, market-value: sanitized-value })
                )
                (ok true)
              )
              ERR-NOT-ASSET-HOLDER
            )
          )
        )
      )
    )
  )
)

;; List asset for sale
(define-public (list-asset-for-sale (asset-id (string-ascii 36)) (sale-price uint))
  (let ((sanitized-asset-id asset-id)
        (sanitized-price sale-price))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let ((asset (map-get? real-estate-assets { asset-id: sanitized-asset-id })))
        (if (is-none asset)
          ERR-ASSET-NOT-EXISTS
          (if (is-eq tx-sender (get current-holder (unwrap-panic asset)))
            (begin
              (map-set real-estate-assets
                { asset-id: sanitized-asset-id }
                (merge (unwrap-panic asset) { listed-for-sale: true, sale-price: sanitized-price })
              )
              (ok true)
            )
            ERR-NOT-ASSET-HOLDER
          )
        )
      )
    )
  )
)

;; Remove asset from sale
(define-public (remove-asset-from-sale (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let ((asset (map-get? real-estate-assets { asset-id: sanitized-asset-id })))
        (if (is-none asset)
          ERR-ASSET-NOT-EXISTS
          (if (is-eq tx-sender (get current-holder (unwrap-panic asset)))
            (begin
              (map-set real-estate-assets
                { asset-id: sanitized-asset-id }
                (merge (unwrap-panic asset) { listed-for-sale: false })
              )
              (ok true)
            )
            ERR-NOT-ASSET-HOLDER
          )
        )
      )
    )
  )
)

;; Initiate purchase (put funds in holding)
(define-public (initiate-purchase-transaction (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (asset (map-get? real-estate-assets { asset-id: sanitized-asset-id }))
        (existing-holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
      )
        (if (is-none asset)
          ERR-ASSET-NOT-EXISTS
          (let ((asset-data (unwrap-panic asset)))
            (if (not (get listed-for-sale asset-data))
              ERR-ASSET-NOT-LISTED
              (if (is-some existing-holding)
                ERR-TRANSACTION-EXISTS
                (let ((amount (get sale-price asset-data)))
                  (if (< (stx-get-balance tx-sender) amount)
                    ERR-INSUFFICIENT-BALANCE
                    (begin
                      ;; Transfer STX to holding (contract itself)
                      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
                      
                      ;; Create holding entry
                      (map-set holding-transactions
                        { asset-id: sanitized-asset-id }
                        {
                          purchaser: tx-sender,
                          vendor: (get current-holder asset-data),
                          transaction-amount: amount,
                          validator-confirmed: false,
                          purchaser-confirmed: true, ;; Purchaser confirms by initiating
                          vendor-confirmed: false,
                          deadline-height: (+ block-height u1440) ;; ~10 days in blocks
                        }
                      )
                      (ok true)
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Vendor confirms transaction
(define-public (confirm-transaction-as-vendor (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (asset (map-get? real-estate-assets { asset-id: sanitized-asset-id }))
        (holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
      )
        (if (or (is-none asset) (is-none holding))
          ERR-TRANSACTION-NOT-EXISTS
          (let (
            (asset-data (unwrap-panic asset))
            (holding-data (unwrap-panic holding))
          )
            (if (not (is-eq tx-sender (get current-holder asset-data)))
              ERR-NOT-ASSET-HOLDER
              (if (> block-height (get deadline-height holding-data))
                ERR-TRANSACTION-DEADLINE-PASSED
                (begin
                  (map-set holding-transactions
                    { asset-id: sanitized-asset-id }
                    (merge holding-data { vendor-confirmed: true })
                  )
                  (ok true)
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Validator confirms transaction after verification
(define-public (confirm-transaction-as-validator (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (asset (map-get? real-estate-assets { asset-id: sanitized-asset-id }))
        (holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
        (validator-status (map-get? certified-validators { validator: tx-sender }))
      )
        (if (is-none validator-status)
          ERR-VALIDATOR-NOT_EXISTS
          (if (not (get active-status (unwrap-panic validator-status)))
            ERR-UNAUTHORIZED-ACCESS
            (if (or (is-none asset) (is-none holding))
              ERR-TRANSACTION-NOT-EXISTS
              (let ((holding-data (unwrap-panic holding)))
                (if (> block-height (get deadline-height holding-data))
                  ERR-TRANSACTION-DEADLINE-PASSED
                  (begin
                    (map-set holding-transactions
                      { asset-id: sanitized-asset-id }
                      (merge holding-data { validator-confirmed: true })
                    )
                    (ok true)
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Complete asset transfer when all confirmations are in place
(define-public (finalize-transfer (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (asset (map-get? real-estate-assets { asset-id: sanitized-asset-id }))
        (holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
      )
        (if (or (is-none asset) (is-none holding))
          ERR-TRANSACTION-NOT-EXISTS
          (let (
            (asset-data (unwrap-panic asset))
            (holding-data (unwrap-panic holding))
          )
            (if (> block-height (get deadline-height holding-data))
              ERR-TRANSACTION-DEADLINE-PASSED
              (if (and 
                    (get vendor-confirmed holding-data)
                    (get purchaser-confirmed holding-data)
                    (get validator-confirmed holding-data)
                  )
                (begin
                  ;; Transfer funds from holding to vendor
                  (try! (as-contract (stx-transfer? (get transaction-amount holding-data) tx-sender (get vendor holding-data))))
                  
                  ;; Transfer asset to purchaser
                  (map-set real-estate-assets
                    { asset-id: sanitized-asset-id }
                    (merge asset-data { 
                      current-holder: (get purchaser holding-data),
                      listed-for-sale: false,
                      latest-transfer-block: block-height
                    })
                  )
                  
                  ;; Clear the holding
                  (map-delete holding-transactions { asset-id: sanitized-asset-id })
                  
                  (ok true)
                )
                ERR-TRANSACTION-NOT_COMPLETE
              )
            )
          )
        )
      )
    )
  )
)

;; Cancel transaction and refund - can be called by any party before completion
(define-public (cancel-transaction (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
      )
        (if (is-none holding)
          ERR-TRANSACTION-NOT-EXISTS
          (let ((holding-data (unwrap-panic holding)))
            (if (and 
                  (not (is-eq tx-sender (get purchaser holding-data)))
                  (not (is-eq tx-sender (get vendor holding-data)))
                  (not (is-certified-validator tx-sender))
                )
              ERR-UNAUTHORIZED-ACCESS
              (begin
                ;; Refund the purchaser
                (try! (as-contract (stx-transfer? (get transaction-amount holding-data) tx-sender (get purchaser holding-data))))
                
                ;; Clear the holding
                (map-delete holding-transactions { asset-id: sanitized-asset-id })
                
                (ok true)
              )
            )
          )
        )
      )
    )
  )
)

;; Auto-refund expired transactions - anyone can call
(define-public (refund-expired-transaction (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      ERR-INVALID-INPUT
      (let (
        (holding (map-get? holding-transactions { asset-id: sanitized-asset-id }))
      )
        (if (is-none holding)
          ERR-TRANSACTION-NOT-EXISTS
          (let ((holding-data (unwrap-panic holding)))
            (if (<= block-height (get deadline-height holding-data))
              ERR-NOT-EXPIRED
              (begin
                ;; Refund the purchaser
                (try! (as-contract (stx-transfer? (get transaction-amount holding-data) tx-sender (get purchaser holding-data))))
                
                ;; Clear the holding
                (map-delete holding-transactions { asset-id: sanitized-asset-id })
                
                (ok true)
              )
            )
          )
        )
      )
    )
  )
)

;; Add a validator (only platform administrator)
(define-public (add-validator (validator principal) (operating-region (string-ascii 50)))
  (let ((sanitized-validator validator)
        (sanitized-region operating-region))
    (if (not (is-platform-admin))
      ERR-UNAUTHORIZED-ACCESS
      (if (not (is-valid-region sanitized-region))
        ERR-INVALID-INPUT
        (let ((existing-validator (map-get? certified-validators { validator: sanitized-validator })))
          (if (is-some existing-validator)
            ERR-VALIDATOR-ALREADY-EXISTS
            (begin
              (map-set certified-validators
                { validator: sanitized-validator }
                { active-status: true, operating-region: sanitized-region }
              )
              (ok true)
            )
          )
        )
      )
    )
  )
)

;; Deactivate a validator (only platform administrator)
(define-public (deactivate-validator (validator principal))
  (let ((sanitized-validator validator))
    (if (not (is-platform-admin))
      ERR-UNAUTHORIZED-ACCESS
      (let ((existing-validator (map-get? certified-validators { validator: sanitized-validator })))
        (if (is-none existing-validator)
          ERR-VALIDATOR-NOT_EXISTS
          (begin
            (map-set certified-validators
              { validator: sanitized-validator }
              (merge (unwrap-panic existing-validator) { active-status: false })
            )
            (ok true)
          )
        )
      )
    )
  )
)

;; Helper to check if sender is certified validator
(define-private (is-certified-validator (user principal))
  (let ((validator-status (map-get? certified-validators { validator: user })))
    (and (is-some validator-status) (get active-status (unwrap-panic validator-status)))
  )
)

;; Transfer platform administration (only current administrator)
(define-public (transfer-platform-admin (new-admin principal))
  (let ((sanitized-new-admin new-admin))
    (if (not (is-platform-admin))
      ERR-UNAUTHORIZED-ACCESS
      (begin
        (var-set platform-admin sanitized-new-admin)
        (ok true)
      )
    )
  )
)

;; Read-only functions for querying the contract state

;; Get asset details
(define-read-only (get-asset (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      none
      (map-get? real-estate-assets { asset-id: sanitized-asset-id })
    )
  )
)

;; Check if address is the asset holder
(define-read-only (is-asset-holder (asset-id (string-ascii 36)) (address principal))
  (let ((sanitized-asset-id asset-id)
        (sanitized-address address))
    (if (not (is-valid-asset-id sanitized-asset-id))
      false
      (let ((asset (map-get? real-estate-assets { asset-id: sanitized-asset-id })))
        (if (is-none asset)
          false
          (is-eq sanitized-address (get current-holder (unwrap-panic asset)))
        )
      )
    )
  )
)

;; Get holding transaction details
(define-read-only (get-holding-details (asset-id (string-ascii 36)))
  (let ((sanitized-asset-id asset-id))
    (if (not (is-valid-asset-id sanitized-asset-id))
      none
      (map-get? holding-transactions { asset-id: sanitized-asset-id })
    )
  )
)

;; Check if address is an active validator
(define-read-only (is-validator-active (address principal))
  (let ((sanitized-address address)
        (validator-data (map-get? certified-validators { validator: sanitized-address })))
    (if (is-none validator-data)
      false
      (get active-status (unwrap-panic validator-data))
    )
  )
)

;; Get validator details
(define-read-only (get-validator-details (address principal))
  (let ((sanitized-address address))
    (map-get? certified-validators { validator: sanitized-address })
  )
)