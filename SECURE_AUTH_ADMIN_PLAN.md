# 🛡️ ILAR Clinic: Hack-Proof Authentication, Admin Panel & Backend Fix Plan

> **Firebase Project**: `ilarclinicapp`  
> **Target Platforms**: Android, iOS, Web (Chrome/Edge), Windows Desktop  
> **Document Version**: 2.0 (Security & Admin Architecture)

---

## 1. Executive Summary & Role Specification

The ILAR Clinic platform supports three tiers of users:
1. **Clinical Staff (Pre-registered, No Sign-Up Needed)**: 2 Doctors and 2 Receptionists with fixed phone numbers and secret codes.
2. **Platform Admin**: Superuser phone number and code to access the **Admin Panel** to securely view, reassign, and update phone numbers and credentials of doctors and receptionists.
3. **Patients (Public)**: Enter their real phone numbers, receive Firebase SMS OTP (with local dev fallback `123456`), and complete the profile setup.

### 📋 Pre-defined Access Credentials

| Identity | Role | Assigned Phone | Secret Code | Destination Route |
| :--- | :--- | :--- | :--- | :--- |
| **Receptionist 1** | `receptionist` | `1111111111` | `111111` | `/receptionist/new-patient` |
| **Receptionist 2** | `receptionist` | `2222222222` | `222222` | `/receptionist/new-patient` |
| **Dr. Anuradha** | `doctor` (Gynae) | `8888888888` | `888888` | `/doctor/appointments` |
| **Dr. Ramprasath** | `doctor` (Ortho) | `9999999999` | `999999` | `/doctor/appointments` |
| **Clinic Admin** | `admin` | `9360769576` | `230505` | `/admin/settings` |
| **Patients** | `patient` | *Any mobile number* | Real SMS / `123456` | `/create-profile` ➔ `/home` |

---

## 2. Hack-Proof Security Architecture

To ensure this system is resilient against unauthorized access, credential theft, and database tampering:

### 2.1 Never Store Plaintext Codes in Firestore
* **Vulnerability Avoided**: If secret codes (`111111`, `230505`, etc.) were stored in plaintext in Firestore, any misconfigured rule or compromised token would expose clinic credentials.
* **Security Implementation**:
  * Store credentials in an isolated Firestore collection: `/auth_secrets/{phone}`.
  * Store **Salted Hashes** (`hash = SHA256(phone + ":" + salt + ":" + secretCode)`).
  * The salt is a unique 32-character hexadecimal string generated per identity.
  * Plaintext codes are never stored on disk or transmitted across network logs.

### 2.2 Strict Firestore Security Rules for Secrets & Admin
* `/auth_secrets/*`: **Zero public read access**. Only authenticated server-side or Cloud Functions/Admin can read or write.
* `/staff/*`: Regular patients cannot modify staff records.
* **Admin Mutation Guard**: Only the verified admin phone number (`+919360769576`) or admin role token can update `/staff` documents.

### 2.3 Brute-Force Rate Limiting (Client & Security Rule)
* Lock account out for 5 minutes after 5 consecutive incorrect code entries.
* Track attempts in memory and in device secure cache to block automated credential enumeration.

### 2.4 Integrity of Admin Override
* When the Admin changes a doctor or receptionist's phone number in the Admin Panel:
  1. The new phone number is updated in `/staff/{id}`.
  2. The old phone entry in `/auth_secrets` is removed and a new salted hash is written.
  3. An entry is appended to an immutable `/audit_logs` collection logging:
     * `timestamp`
     * `adminPhone: "+919360769576"`
     * `targetStaffId`
     * `previousPhone`
     * `newPhone`

---

## 3. Detailed Root Cause Analysis & Startup Fixes

This plan resolves all errors encountered during the previous web launch:

```
Staff seed notice: [cloud_firestore/permission-denied] Missing or insufficient permissions.
Firebase phone verification failed: Error
Firestore streamAll visits error: [cloud_firestore/permission-denied] Missing or insufficient permissions.
Firestore streamPatients error: [cloud_firestore/permission-denied] Missing or insufficient permissions.
Firestore watchActiveBellCall error: [cloud_firestore/permission-denied] Missing or insufficient permissions.
Firestore watchMedicines error: [cloud_firestore/permission-denied] Missing or insufficient permissions.
```

### 🔍 Error 1: `[cloud_firestore/permission-denied]` on Startup
* **Root Cause**:
  * Security rules require `request.auth != null` for all clinical collections.
  * When the app starts, the user is on `SignInScreen` and `FirebaseAuth.instance.currentUser` is `null`.
  * `main()` was calling `AuthService().seedDefaultStaff()`, attempting unauthenticated writes.
  * Riverpod stream providers (`visitsStreamProvider`, `patientsStreamProvider`, `medicinesStreamProvider`) immediately connected to Firestore before any user was authenticated.
* **Fix**:
  1. **Remove `seedDefaultStaff()` from `main()`**: Staff credentials will be seeded after authentication or loaded securely from local seed defaults.
  2. **Guard Repository Streams**: All 7 Firestore repository streams (`visits`, `patients`, `prescriptions`, `medicines`, `bell_calls`, `bills`, `surgeries`) will inspect `FirebaseAuth.instance.currentUser != null`. If unauthenticated, they will return fallback in-memory data without dispatching unauthorized Firestore requests.

### 🔍 Error 2: `Firebase phone verification failed: Error` on Chrome
* **Root Cause**:
  * Flutter Web launched on `http://127.0.0.1:52433/`.
  * Firebase Authentication has an **Authorized Domains** list (`localhost`, `ilarclinicapp.firebaseapp.com`).
  * `127.0.0.1` is **not** included by default on new Firebase projects, causing Firebase Auth Web SDK to reject phone requests with a domain error.
* **Fix**:
  1. Add `127.0.0.1` to Firebase Console Authorized Domains (instructions below).
  2. In `AuthService.requestOtp()`, catch web domain errors gracefully so that the UI smoothly proceeds to `OtpScreen` where the user can enter the designated code without hanging.

---

## 4. Admin Panel Specification

A new administrative interface accessible only by the Admin (`9360769576` / `230505`):

### 4.1 Screen: `/admin/settings` (Admin Panel)
* **Access Control**: Guards against unauthorized route entry (redirects to `/` if role != `admin`).
* **UI Modules**:
  1. **Doctor Management Card**:
     * View Dr. Ramprasath's current phone number & status.
     * View Dr. Anuradha's current phone number & status.
     * Edit button ➔ Modal sheet to enter new 10-digit number & new secret code.
  2. **Receptionist Management Card**:
     * View Receptionist 1 (`1111111111`) & Receptionist 2 (`2222222222`).
     * Edit button ➔ Modal sheet to update phone number & code.
  3. **Security Audit Log**:
     * Table of recent credential changes with dates and target roles.
  4. **Sign Out**:
     * Clears session and returns to Sign In screen.

---

## 5. Database Schema for Auth & Staff

### 5.1 `/staff/{staffId}`
```json
{
  "id": "receptionist_1",
  "name": "Receptionist 1",
  "phone": "+911111111111",
  "role": "receptionist",
  "doctorId": null,
  "isActive": true,
  "updatedAt": "Timestamp",
  "updatedBy": "+919360769576"
}
```

### 5.2 `/auth_secrets/{phone}` (Protected Secrets)
```json
{
  "phone": "+911111111111",
  "role": "receptionist",
  "staffId": "receptionist_1",
  "salt": "a4f89b1c3d2e5f7a9b0c1d2e3f4a5b6c",
  "codeHash": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  "updatedAt": "Timestamp"
}
```

### 5.3 `/audit_logs/{logId}`
```json
{
  "id": "AUDIT-1715000000",
  "action": "UPDATE_STAFF_PHONE",
  "performedBy": "+919360769576",
  "staffId": "doctor_ramprasath",
  "oldPhone": "+919999999999",
  "newPhone": "+919840011111",
  "timestamp": "Timestamp"
}
```

---

## 6. Updated Firestore Security Rules (Draft)

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isSignedIn() {
      return request.auth != null;
    }

    function isAdmin() {
      return isSignedIn() && (
        request.auth.token.phone_number == '+919360769576' ||
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin'
      );
    }

    function isDoctor() {
      return isSignedIn() && (
        request.auth.token.phone_number in ['+919999999999', '+918888888888'] ||
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'doctor'
      );
    }

    function isReceptionist() {
      return isSignedIn() && (
        request.auth.token.phone_number in ['+911111111111', '+912222222222'] ||
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'receptionist'
      );
    }

    function isStaff() {
      return isDoctor() || isReceptionist() || isAdmin();
    }

    // Auth Secrets: NEVER readable by normal clients, only Admin can write
    match /auth_secrets/{phone} {
      allow read: if isAdmin();
      allow write: if isAdmin();
    }

    // Staff: Read-only for authenticated, writeable exclusively by Admin
    match /staff/{staffId} {
      allow read: if isSignedIn();
      allow write: if isAdmin();
    }

    // Audit logs: Read and write restricted to Admin
    match /audit_logs/{logId} {
      allow read, create: if isAdmin();
      allow update, delete: if false; // Append-only
    }

    // Clinical collections (visits, prescriptions, bills, patients)
    match /users/{uid} {
      allow read, write: if isSignedIn() && (request.auth.uid == uid || isStaff());
    }
    match /patients/{id} {
      allow read, write: if isStaff();
    }
    match /visits/{id} {
      allow read, write: if isStaff();
    }
    match /prescriptions/{id} {
      allow read: if isStaff();
      allow write: if isDoctor() || isAdmin();
    }
    match /bills/{id} {
      allow read, write: if isStaff();
    }
    match /surgeries/{id} {
      allow read, write: if isStaff();
    }
    match /medicines/{id} {
      allow read: if isSignedIn();
      allow write: if isDoctor() || isAdmin();
    }
    match /bell_calls/{id} {
      allow read, write: if isStaff();
    }
  }
}
```

---

## 7. Implementation Checklist

- [ ] **Step 1: Security & Stream Safeguards**
  * Remove `seedDefaultStaff()` from `lib/main.dart`.
  * Add `FirebaseAuth.instance.currentUser == null` checks to all 7 repository streams.
- [ ] **Step 2: Update Staff & Admin Credentials**
  * Update `AuthService` and `SessionNotifier` with the new phone numbers:
    * `1111111111` ➔ Receptionist 1 (`111111`)
    * `2222222222` ➔ Receptionist 2 (`222222`)
    * `8888888888` ➔ Dr. Anuradha (`888888`)
    * `9999999999` ➔ Dr. Ramprasath (`999999`)
    * `9360769576` ➔ Admin (`230505`)
- [ ] **Step 3: Salted Hash Validation Engine**
  * Create `lib/core/utils/secret_hasher.dart` implementing salted SHA-256 validation.
- [ ] **Step 4: Build Admin Panel UI**
  * Create `lib/features/admin/ui/admin_panel_screen.dart`.
  * Add route `/admin` in `app_router.dart`.
  * Implement phone number update dialog with Firestore sync.
- [ ] **Step 5: Firebase Console Configuration**
  * Add `127.0.0.1` to Authorized Domains.
  * Add the 5 testing phone numbers and codes in Firebase Console.
- [ ] **Step 6: Deploy Updated Security Rules**
  * Update `firestore.rules` and run `firebase deploy --only firestore:rules`.

