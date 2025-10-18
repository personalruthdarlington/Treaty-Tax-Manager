# International Tax Treaty Compliance Smart Contract

## Overview

This Clarity smart contract provides an automated system for managing bilateral tax treaties, calculating withholding tax rates, and ensuring compliance for cross-border payments. The contract maintains a registry of international tax treaties, applies appropriate withholding rates based on income types, and validates tax residency certificates to determine treaty benefits eligibility.

## Core Features

### Treaty Management
- Register bilateral tax treaties between country pairs
- Track treaty effective and expiration dates
- Update treaty status (active, expired, suspended)
- Retrieve treaty details by country pair

### Withholding Rate Configuration
- Configure withholding rates for specific treaty and income type combinations
- Rates expressed in basis points (10000 = 100%)
- Track rate modification history with block height and principal
- Query applicable rates by treaty and income classification

### Tax Residency Certificates
- Issue certificates validating tax residency for treaty benefits
- Set certificate expiration dates
- Revoke certificates when necessary
- Validate certificate status and expiration

### Compliant Transaction Processing
- Automatic tax withholding calculation based on applicable treaties
- Certificate validation for reduced withholding rates
- Transaction record keeping with full audit trail
- Net payment calculation after withholding

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u401)`: Caller is not authorized
- `ERR-INVALID-COUNTRY-CODE (u402)`: Invalid country code format
- `ERR-TREATY-NOT-FOUND (u403)`: No treaty exists for country pair
- `ERR-INVALID-INCOME-TYPE (u404)`: Invalid income classification
- `ERR-INVALID-WITHHOLDING-RATE (u405)`: Rate outside valid range
- `ERR-COMPLIANCE-RECORD-EXISTS (u406)`: Record already exists
- `ERR-COMPLIANCE-RECORD-NOT-FOUND (u407)`: Record not found
- `ERR-INVALID-AMOUNT (u408)`: Invalid monetary amount
- `ERR-CERTIFICATE-EXPIRED (u409)`: Certificate expired or invalid
- `ERR-CERTIFICATE-NOT-FOUND (u410)`: Certificate does not exist
- `ERR-INVALID-TREATY-ID (u411)`: Treaty ID outside valid range
- `ERR-INVALID-CERTIFICATE-TYPE (u412)`: Invalid certificate type
- `ERR-INVALID-PRINCIPAL (u413)`: Invalid principal address
- `ERR-INVALID-CERTIFICATE-ID (u414)`: Certificate ID outside valid range

### Validation Limits
- Country codes: Maximum 3 characters
- Income types: Maximum 50 characters
- Certificate types: Maximum 20 characters
- Withholding rates: 0-10000 basis points (0-100%)
- Treaty IDs: 1-999999
- Certificate IDs: 1-999999

## Public Functions

### register-bilateral-tax-treaty
Registers a new bilateral tax treaty between two countries.

**Parameters:**
- `source-country`: 3-character country code
- `destination-country`: 3-character country code
- `treaty-effective-date`: Block height when treaty becomes effective
- `treaty-expiration-date`: Block height when treaty expires

**Returns:** Treaty identifier (uint)

**Authorization:** Contract administrator only

### modify-treaty-status
Updates the status of an existing treaty.

**Parameters:**
- `source-country`: 3-character country code
- `destination-country`: 3-character country code
- `updated-status`: New status string (max 10 characters)

**Returns:** Boolean success indicator

**Authorization:** Contract administrator only

### configure-withholding-rate
Sets or updates the withholding rate for a specific treaty and income type.

**Parameters:**
- `treaty-identifier`: Treaty ID
- `income-classification`: Income type (max 50 characters)
- `rate-in-basis-points`: Withholding rate (0-10000)

**Returns:** Boolean success indicator

**Authorization:** Contract administrator only

### grant-residency-certificate
Issues a new tax residency certificate to a principal.

**Parameters:**
- `certificate-holder`: Principal receiving the certificate
- `residency-country`: 3-character country code
- `certificate-classification`: Certificate type (max 20 characters)
- `certificate-expiration-block`: Block height when certificate expires

**Returns:** Certificate identifier (uint)

**Authorization:** Contract administrator only

### cancel-residency-certificate
Revokes an existing tax residency certificate.

**Parameters:**
- `certificate-identifier`: Certificate ID to revoke

**Returns:** Boolean success indicator

**Authorization:** Contract administrator only

### execute-compliant-transaction
Processes a cross-border payment with automatic tax withholding.

**Parameters:**
- `payment-recipient`: Principal receiving the payment
- `originating-country`: 3-character source country code
- `recipient-country`: 3-character destination country code
- `income-classification`: Type of income being paid
- `gross-payment-amount`: Payment amount before withholding
- `certificate-identifier`: Optional certificate ID for reduced rates

**Returns:** Object containing:
- `transaction-identifier`: Transaction ID
- `calculated-tax-withheld`: Amount withheld for taxes
- `payment-net-amount`: Net payment after withholding

**Authorization:** Any principal (validates certificate ownership if provided)

## Read-Only Functions

### fetch-withholding-rate
Retrieves the withholding rate for a treaty and income type.

**Parameters:**
- `treaty-identifier`: Treaty ID
- `income-classification`: Income type

**Returns:** Rate details including basis points, last modified block, and modifier principal

### fetch-treaty-details
Retrieves treaty information for a country pair.

**Parameters:**
- `source-country`: 3-character country code
- `destination-country`: 3-character country code

**Returns:** Treaty details including ID, dates, and status

### fetch-transaction-record
Retrieves the compliance record for a transaction.

**Parameters:**
- `transaction-identifier`: Transaction ID

**Returns:** Complete transaction details including parties, amounts, and withholding

### fetch-certificate-details
Retrieves certificate information by ID.

**Parameters:**
- `certificate-identifier`: Certificate ID

**Returns:** Certificate details including holder, country, type, dates, and status

### fetch-contract-metadata
Retrieves current contract state information.

**Returns:** Object containing:
- Next available IDs for treaties, transactions, and certificates
- Contract administrator principal

### verify-compliance-prerequisites
Validates whether a transaction can be processed with current treaty and certificate setup.

**Parameters:**
- `source-country`: 3-character country code
- `destination-country`: 3-character country code
- `income-classification`: Income type
- `certificate-identifier`: Optional certificate ID

**Returns:** Object containing:
- `treaty-exists`: Boolean
- `rate-available`: Boolean
- `certificate-valid`: Boolean
- `recommended-rate`: Optional withholding rate

## Data Structures

### Bilateral Tax Treaties Map
Key: `{source-country, destination-country}`
Value: `{treaty-identifier, treaty-effective-date, treaty-expiration-date, treaty-status}`

### Treaty Withholding Rates Map
Key: `{treaty-identifier, income-classification}`
Value: `{withholding-rate-basis-points, rate-last-modified-block, rate-modified-by-principal}`

### International Transaction Records Map
Key: `{transaction-identifier}`
Value: Complete transaction details including parties, countries, amounts, rates, and certificate

### Residency Tax Certificates Map
Key: `{certificate-identifier}`
Value: Certificate details including holder, country, type, dates, and status

## Usage Example

### Setting Up a Treaty
1. Register treaty: `(register-bilateral-tax-treaty "USA" "GBR" u100000 u200000)`
2. Configure rate: `(configure-withholding-rate u1 "dividends" u1500)` (15%)
3. Issue certificate: `(grant-residency-certificate 'SP... "GBR" "residence" u150000)`

### Processing a Payment
```clarity
(execute-compliant-transaction 
  'SP2RECIPIENT... 
  "USA" 
  "GBR" 
  "dividends" 
  u1000000 
  (some u1))
```

This will:
- Locate the USA-GBR treaty
- Apply 15% withholding rate for dividends
- Validate certificate u1 belongs to recipient
- Calculate tax withheld: 150000
- Return net payment: 850000

## Security Considerations

- All administrative functions require contract administrator authorization
- Certificate validation ensures only the certificate holder can use it
- Expired certificates are automatically rejected
- All transactions are permanently recorded for audit purposes
- Country codes and identifiers are validated for format and range
- Principals are validated to prevent null address usage

## Limitations

- Country codes limited to 3 ASCII characters
- Maximum withholding rate is 100% (10000 basis points)
- Treaty and certificate IDs have maximum values of 999999
- Once a transaction is recorded, it cannot be modified or deleted
- Treaty status changes do not retroactively affect existing transactions

## Contract Administration

The contract administrator is set to the transaction sender who deploys the contract. The administrator has exclusive access to:
- Registering and modifying treaties
- Configuring withholding rates
- Issuing and revoking certificates

There is no mechanism to transfer administrator privileges after deployment.