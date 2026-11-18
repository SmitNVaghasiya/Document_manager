# DocVault V1 - Test Cases Documentation

## Overview
This document provides comprehensive test cases for DocVault V1, covering all functionalities with detailed steps, expected results, and edge cases. The tests are categorized into backend unit tests, integration tests, and frontend widget tests.

## Backend Unit Tests

### 1. Document Service Tests

#### 1.1 Create Document
- **Test Case ID**: TC001
- **Description**: Test document creation with valid data
- **Pre-conditions**: Database initialized, valid file data
- **Steps**:
  1. Call `createDocument()` with valid parameters
  2. Provide name, file data, original filename, category ID
  3. Verify return value is not null
- **Expected Result**: Document object returned with valid ID and file path
- **Edge Cases**:
  - Null name (should fail)
  - Empty file data (should fail)
  - Invalid category ID (should fail)
  - Large file size (should auto-compress or fail gracefully)

#### 1.2 Get All Documents
- **Test Case ID**: TC002
- **Description**: Test retrieval of all documents
- **Pre-conditions**: At least one document exists
- **Steps**:
  1. Call `getAllDocuments()`
  2. Verify return value is a List
  3. Check list contains expected documents
- **Expected Result**: List of Document objects matching database records
- **Edge Cases**:
  - No documents in database (should return empty list)
  - Deleted documents (should exclude if includeDeleted is false)
  - Large number of documents (performance test)

#### 1.3 Update Document Priority
- **Test Case ID**: TC003
- **Description**: Test updating document priority
- **Pre-conditions**: Document exists with ID
- **Steps**:
  1. Call `updateDocumentPriority()` with valid document ID and priority
  2. Verify return value is true
  3. Retrieve document and verify priority changed
- **Expected Result**: Priority value updated in database
- **Edge Cases**:
  - Invalid document ID (should return false)
  - Priority value out of range (should handle gracefully)
  - Priority conflicts (same priority for multiple docs)

#### 1.4 Delete Document
- **Test Case ID**: TC004
- **Description**: Test soft deletion of document
- **Pre-conditions**: Document exists
- **Steps**:
  1. Call `deleteDocument()` with valid ID
  2. Verify return value is true
  3. Attempt to retrieve document (should not appear in normal query)
- **Expected Result**: Document marked as deleted but still in database
- **Edge Cases**:
  - Invalid document ID (should return false)
  - Already deleted document (should still return true)
  - Document file doesn't exist on disk (should still delete record)

#### 1.5 Update Document Expiry
- **Test Case ID**: TC005
- **Description**: Test updating document expiry date
- **Pre-conditions**: Document exists
- **Steps**:
  1. Call `updateDocumentExpiry()` with document ID and future date
  2. Verify return value is true
  3. Check if `isExpired` status is correct based on date
- **Expected Result**: Expiry date updated and expired status calculated
- **Edge Cases**:
  - Past expiry date (should mark as expired immediately)
  - Null expiry date (should clear expiry)
  - Same date as current (should not be expired)

### 2. Security Service Tests

#### 2.1 Set PIN
- **Test Case ID**: TC006
- **Description**: Test setting a new PIN
- **Pre-conditions**: No existing PIN or existing PIN verified
- **Steps**:
  1. Call `setPin()` with valid 4-digit PIN
  2. Verify return value is true
  3. Check if PIN can be retrieved and verified
- **Expected Result**: PIN securely stored and can be verified
- **Edge Cases**:
  - Non-numeric PIN (should fail)
  - PIN with less than 4 digits (should fail)
  - PIN with more than 4 digits (should fail)
  - Special characters in PIN (should fail)

#### 2.2 Verify PIN
- **Test Case ID**: TC007
- **Description**: Test verifying PIN
- **Pre-conditions**: PIN already set
- **Steps**:
  1. Call `verifyPin()` with correct PIN
  2. Verify return value is true
  3. Call `verifyPin()` with wrong PIN
  4. Verify return value is false
- **Expected Result**: Correct PIN returns true, wrong PIN returns false
- **Edge Cases**:
  - No PIN set (should return false)
  - Empty PIN string (should return false)
  - PIN with spaces (should fail)

#### 2.3 Biometric Authentication
- **Test Case ID**: TC008
- **Description**: Test biometric authentication capability
- **Pre-conditions**: Device supports biometrics
- **Steps**:
  1. Call `canAuthenticateWithBiometrics()`
  2. Verify return value is true
  3. Call `getAvailableBiometrics()`
  4. Verify list is not empty
- **Expected Result**: Device capabilities reflected accurately
- **Edge Cases**:
  - Device without biometric support (should return false/empty)
  - Biometric permissions denied (should handle gracefully)

### 3. File Storage Tests

#### 3.1 Save File
- **Test Case ID**: TC009
- **Description**: Test saving file to storage
- **Pre-conditions**: Valid file data
- **Steps**:
  1. Call `saveFile()` with file data and name
  2. Verify return value is valid file path
  3. Check file exists at returned path
- **Expected Result**: File saved successfully with unique name
- **Edge Cases**:
  - Very large file (should handle with compression or fail gracefully)
  - Invalid file name characters (should sanitize)
  - Insufficient storage space (should return error)

#### 3.2 Create Thumbnail
- **Test Case ID**: TC010
- **Description**: Test thumbnail creation
- **Pre-conditions**: Valid image file exists
- **Steps**:
  1. Call `createThumbnail()` with image file path
  2. Verify return value is valid thumbnail path or null
  3. Check thumbnail exists and is accessible
- **Expected Result**: Thumbnail created successfully or null for non-images
- **Edge Cases**:
  - Non-image file (should return null)
  - Corrupted image file (should return null)
  - Very large image (should resize)

#### 3.3 File Size Check
- **Test Case ID**: TC011
- **Description**: Test file size retrieval
- **Pre-conditions**: File exists
- **Steps**:
  1. Call `getFileSize()` with valid file path
  2. Verify return value is positive integer
  3. Check if size matches actual file
- **Expected Result**: Correct file size returned
- **Edge Cases**:
  - Non-existent file (should return 0)
  - No read permissions (should return 0)

## Integration Tests

### 4. Database Integration Tests

#### 4.1 Document CRUD Operations
- **Test Case ID**: TC012
- **Description**: Complete document lifecycle test
- **Pre-conditions**: Clean database state
- **Steps**:
  1. Create a document
  2. Retrieve the document by ID
  3. Update the document
  4. Delete the document
  5. Verify deletion
- **Expected Result**: All operations succeed and data is consistent
- **Edge Cases**:
  - Simultaneous operations (should handle concurrency)
  - Database locked (should handle gracefully)

#### 4.2 Category Management
- **Test Case ID**: TC013
- **Description**: Test category operations
- **Pre-conditions**: Database initialized
- **Steps**:
  1. Retrieve all categories
  2. Verify system categories exist
  3. Test foreign key constraint with documents
- **Expected Result**: Categories available and linked properly
- **Edge Cases**:
  - Trying to delete category with documents (should fail with constraint)
  - Duplicate category names (should fail with constraint)

#### 4.3 Priority System Integration
- **Test Case ID**: TC014
- **Description**: Test 3-tier priority system
- **Pre-conditions**: Multiple documents exist
- **Steps**:
  1. Set different priority levels for multiple documents
  2. Mark some as loved/needed
  3. Call `getHomeScreenDocuments()`
  4. Verify correct grouping and ordering
- **Expected Result**: Documents grouped correctly in 3 tiers
- **Edge Cases**:
  - Multiple documents with same priority (should handle)
  - Mixed priority and loved status (should prioritize correctly)

### 5. Security Integration Tests

#### 5.1 PIN Protection Flow
- **Test Case ID**: TC015
- **Description**: Complete PIN protection flow
- **Pre-conditions**: App freshly installed
- **Steps**:
  1. Check if PIN set (should be false)
  2. Set a new PIN
  3. Verify PIN works
  4. Clear PIN and verify cleared
- **Expected Result**: PIN system works end-to-end
- **Edge Cases**:
  - Multiple incorrect PIN attempts (should lock temporarily)
  - App backgrounding during PIN entry (should maintain state)

#### 5.2 Document Security
- **Test Case ID**: TC016
- **Description**: Test document security measures
- **Pre-conditions**: Locked document exists
- **Steps**:
  1. Try to access locked document without unlock
  2. Verify access is restricted
  3. Unlock and access document
  4. Verify access is granted
- **Expected Result**: Security measures prevent unauthorized access
- **Edge Cases**:
  - App restart with locked document (should maintain lock state)

## Frontend Widget Tests

### 6. UI Component Tests

#### 6.1 Document Upload Screen
- **Test Case ID**: TC017
- **Description**: Test document upload functionality
- **Pre-conditions**: User is on upload screen
- **Steps**:
  1. Tap camera button and simulate photo
  2. Tap gallery button and select file
  3. Fill in document name
  4. Select category
  5. Submit form
- **Expected Result**: Document successfully uploaded and visible
- **Edge Cases**:
  - Empty name field (should show validation error)
  - No category selected (should show validation error)
  - Large file (should show compression indicator)

#### 6.2 Document List Screen
- **Test Case ID**: TC018
- **Description**: Test document list display
- **Pre-conditions**: Multiple documents exist
- **Steps**:
  1. Load document list screen
  2. Verify documents appear in correct order
  3. Test pull-to-refresh
  4. Test search functionality
- **Expected Result**: Documents displayed correctly with proper ordering
- **Edge Cases**:
  - Empty document list (should show empty state)
  - Many documents (should load efficiently)
  - Slow network (should handle gracefully)

#### 6.3 PIN Setup Screen
- **Test Case ID**: TC019
- **Description**: Test PIN setup flow
- **Pre-conditions**: First app launch
- **Steps**:
  1. Enter 4-digit PIN
  2. Confirm PIN
  3. Verify success message
  4. Navigate away and return
- **Expected Result**: PIN set and persisted
- **Edge Cases**:
  - Mismatched PINs (should show error)
  - Non-numeric input (should prevent)
  - Less than 4 digits (should prevent)

#### 6.4 Home Screen
- **Test Case ID**: TC020
- **Description**: Test home screen with 3-tier system
- **Pre-conditions**: Various documents with different priorities exist
- **Steps**:
  1. Load home screen
  2. Verify 3-tier layout appears
  3. Check priority documents at top
  4. Verify loved/needed and other sections
- **Expected Result**: Home screen displays all 3 tiers correctly
- **Edge Cases**:
  - No priority documents (priority section hidden)
  - No loved documents (loved section hidden)
  - Mixed state (all sections appear as needed)

## Performance Tests

### 7. Performance Tests

#### 7.1 Large Document Collection
- **Test Case ID**: TC021
- **Description**: Test performance with large number of documents
- **Pre-conditions**: 100+ documents in database
- **Steps**:
  1. Load document list screen
  2. Measure load time
  3. Scroll through list
  4. Test search performance
- **Expected Result**: UI remains responsive (load <2s, scroll smooth)
- **Edge Cases**:
  - 500+ documents (should still perform well)
  - Low memory conditions (should handle gracefully)

#### 7.2 Database Performance
- **Test Case ID**: TC022
- **Description**: Test database query performance
- **Pre-conditions**: Large database with 200+ records
- **Steps**:
  1. Execute common queries (getAllDocuments, getPriorityDocuments)
  2. Measure execution time
  3. Check for slow queries
- **Expected Result**: Queries execute in <500ms each
- **Edge Cases**:
  - Unindexed queries (should be identified)
  - Concurrent access (should handle without issues)

## Regression Tests

### 8. Core Functionality Tests

#### 8.1 Complete Document Flow
- **Test Case ID**: TC023
- **Description**: Complete end-to-end document management
- **Pre-conditions**: Fresh app state
- **Steps**:
  1. Set up PIN
  2. Upload document
  3. Set expiry date
  4. Mark as priority
  5. View document
  6. Modify document
  7. Delete document
- **Expected Result**: All steps complete without errors
- **Edge Cases**:
  - App termination mid-flow (should resume gracefully)
  - Permission denial (should handle gracefully)

#### 8.2 Security Flow
- **Test Case ID**: TC024
- **Description**: Complete security protection flow
- **Pre-conditions**: App with security features
- **Steps**:
  1. Lock app
  2. Reopen and enter wrong PIN
  3. Enter correct PIN
  4. Access locked documents
  5. Verify biometric works
- **Expected Result**: Security features work consistently
- **Edge Cases**:
  - Multiple failed attempts (should lock temporarily)
  - Biometric failure (should fallback to PIN)

## Error Handling Tests

### 9. Error Condition Tests

#### 9.1 File System Errors
- **Test Case ID**: TC025
- **Description**: Test handling of file system errors
- **Pre-conditions**: Device with limited storage
- **Steps**:
  1. Attempt upload when storage is full
  2. Verify user-friendly error message
  3. Attempt save with no permissions
  4. Verify appropriate error handling
- **Expected Result**: Clear error messages, app doesn't crash
- **Edge Cases**:
  - Corrupted file system (should handle gracefully)
  - Read-only file system (should provide clear feedback)

#### 9.2 Database Errors
- **Test Case ID**: TC026
- **Description**: Test handling of database errors
- **Pre-conditions**: Corrupted database scenario
- **Steps**:
  1. Simulate database lock
  2. Attempt CRUD operations
  3. Verify graceful error handling
- **Expected Result**: User-friendly messages, no crashes
- **Edge Cases**:
  - Database disk I/O error (should handle gracefully)
  - Database schema mismatch (should handle gracefully)

## Compatibility Tests

### 10. Device Compatibility Tests

#### 10.1 Different Screen Sizes
- **Test Case ID**: TC027
- **Description**: Test UI on different screen sizes
- **Pre-conditions**: App deployed to different devices
- **Steps**:
  1. Load on small screen device
  2. Load on large screen device
  3. Verify UI components scale properly
- **Expected Result**: Responsive UI on all screen sizes
- **Edge Cases**:
  - Very small screens (should maintain usability)
  - Tablets (should utilize extra space)

#### 10.2 Android Version Compatibility
- **Test Case ID**: TC028
- **Description**: Test on different Android versions
- **Pre-conditions**: App deployed to different Android versions
- **Steps**:
  1. Test biometric features on different versions
  2. Test file access on different versions
  3. Verify all features work consistently
- **Expected Result**: Consistent behavior across Android versions
- **Edge Cases**:
  - Old Android versions (should support gracefully)
  - New Android features (should handle appropriately)

## Test Data Requirements

### Sample Test Data
1. **Document Files**: 
   - Small images (100KB)
   - Large images (5MB)
   - PDF files
   - Corrupted files

2. **User Data**:
   - Valid and invalid PINs
   - Different category combinations
   - Various priority settings

3. **Edge Cases**:
   - Empty data sets
   - Maximum data sets (500+ documents)
   - Mixed data types

## Test Environment Setup
- **Device**: Physical Android device
- **Platform**: Android 8.0+ (minimum target)
- **Permissions**: Storage, Camera, Biometric
- **Network**: Both online and offline scenarios

## Test Execution Strategy
1. **Unit Tests**: Run automatically during CI/CD
2. **Integration Tests**: Run after unit tests pass
3. **Widget Tests**: Run before each release
4. **Performance Tests**: Run monthly or on significant changes
5. **Manual Tests**: For UI/UX validation

## Success Criteria
- All unit tests pass (100% success rate)
- Integration tests pass (100% success rate)
- Widget tests pass (100% success rate)
- Performance requirements met
- No critical or high severity bugs
- All security features working properly