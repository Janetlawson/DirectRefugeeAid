;; AidToken.clar
;; Sophisticated Fungible Token for Humanitarian Aid Donations
;; Features: Admin controls, multiple minters, pausing, mint with metadata, burn, transfer,
;; mint records, blacklisting for compliance, total supply cap, event emissions (simulated via prints).
;; Designed for transparency in aid distribution.

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PAUSED (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INVALID-RECIPIENT (err u103))
(define-constant ERR-INVALID-MINTER (err u104))
(define-constant ERR-ALREADY-REGISTERED (err u105))
(define-constant ERR-METADATA-TOO-LONG (err u106))
(define-constant ERR-BLACKLISTED (err u107))
(define-constant ERR-SUPPLY-CAP-EXCEEDED (err u108))
(define-constant ERR-NOT-OWNER (err u109))
(define-constant MAX-METADATA-LEN u500)
(define-constant MAX-SUPPLY u1000000000000) ;; 1 trillion tokens

(define-fungible-token aid-token u0)

(define-data-var contract-paused bool false)
(define-data-var admin principal CONTRACT-OWNER)
(define-data-var total-supply-cap uint MAX-SUPPLY)

(define-map minters principal bool)
(define-map blacklisted principal bool)
(define-map balances principal uint)
(define-map mint-records uint { amount: uint, recipient: principal, metadata: (string-utf8 500), timestamp: uint })
(define-data-var mint-counter uint u0)

;; Initialization
(begin
  (map-set minters CONTRACT-OWNER true)
)

;; Read-only functions

(define-read-only (get-name)
  (ok "AidToken")
)

(define-read-only (get-symbol)
  (ok "AID")
)

(define-read-only (get-decimals)
  (ok u6)
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply aid-token))
)

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance aid-token account))
)

(define-read-only (get-mint-record (id uint))
  (map-get? mint-records id)
)

(define-read-only (is-minter (account principal))
  (default-to false (map-get? minters account))
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

(define-read-only (is-blacklisted (account principal))
  (default-to false (map-get? blacklisted account))
)

(define-read-only (get-admin)
  (var-get admin)
)

(define-read-only (get-supply-cap)
  (var-get total-supply-cap)
)

;; Public functions

(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (var-set admin new-admin)
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (add-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-some (map-get? minters minter))) ERR-ALREADY-REGISTERED)
    (map-set minters minter true)
    (ok true)
  )
)

(define-public (remove-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (map-set minters minter false)
    (ok true)
  )
)

(define-public (blacklist-address (address principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (map-set blacklisted address true)
    (ok true)
  )
)

(define-public (unblacklist-address (address principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (map-set blacklisted address false)
    (ok true)
  )
)

(define-public (set-supply-cap (new-cap uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-cap (ft-get-supply aid-token)) ERR-INVALID-AMOUNT)
    (var-set total-supply-cap new-cap)
    (ok true)
  )
)

(define-public (mint (amount uint) (recipient principal) (metadata (string-utf8 500)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-PAUSED)
    (asserts! (is-minter tx-sender) ERR-INVALID-MINTER)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-blacklisted recipient)) ERR-BLACKLISTED)
    (asserts! (<= (+ (ft-get-supply aid-token) amount) (var-get total-supply-cap)) ERR-SUPPLY-CAP-EXCEEDED)
    (asserts! (<= (len metadata) MAX-METADATA-LEN) ERR-METADATA-TOO-LONG)
    (let ((id (+ (var-get mint-counter) u1)))
      (try! (ft-mint? aid-token amount recipient))
      (map-set mint-records id { amount: amount, recipient: recipient, metadata: metadata, timestamp: block-height })
      (var-set mint-counter id)
      (print { event: "mint", id: id, amount: amount, recipient: recipient })
      (ok id)
    )
  )
)

(define-public (transfer (amount uint) (sender principal) (recipient principal))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-PAUSED)
    (asserts! (is-eq tx-sender sender) ERR-NOT-OWNER)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-blacklisted sender)) ERR-BLACKLISTED)
    (asserts! (not (is-blacklisted recipient)) ERR-BLACKLISTED)
    (try! (ft-transfer? aid-token amount sender recipient))
    (print { event: "transfer", amount: amount, from: sender, to: recipient })
    (ok true)
  )
)

(define-public (burn (amount uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-PAUSED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-blacklisted tx-sender)) ERR-BLACKLISTED)
    (try! (ft-burn? aid-token amount tx-sender))
    (print { event: "burn", amount: amount, owner: tx-sender })
    (ok true)
  )
)

;; Private helpers (if needed)

(define-private (is-minter (account principal))
  (default-to false (map-get? minters account))
)