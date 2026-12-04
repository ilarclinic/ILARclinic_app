/// Receptionist module translation / localization keys.
/// All user-facing text goes through these static constants.
class RxStrings {
  RxStrings._();

  // App & Shell
  static const appTitle = 'ILAR Clinic — Reception';
  static const navNewPatient = 'New patient';
  static const navQueue = 'Queue';
  static const navBilling = 'Billing';
  static const navSurgeries = 'Surgeries';
  static const navProfile = 'Profile';

  // Common Actions
  static const save = 'Save';
  static const cancel = 'Cancel';
  static const close = 'Close';
  static const search = 'Search';
  static const clear = 'Clear';
  static const confirm = 'Confirm';
  static const edit = 'Edit';
  static const delete = 'Delete';
  static const print = 'Print';
  static const sendSms = 'Send SMS';
  static const markAsPaid = 'Mark as paid';
  static const add = 'Add';
  static const discardChanges = 'Discard changes?';
  static const unsavedChangesWarning =
      'You have unsaved changes. Are you sure you want to discard them?';
  static const keepEditing = 'Keep editing';
  static const discard = 'Discard';

  // Screen 1: New Patient
  static const newPatientTitle = 'New Patient Registration';
  static const mobileNumber = 'Mobile number';
  static const patientName = 'Patient name';
  static const age = 'Age';
  static const years = 'Years';
  static const months = 'Months';
  static const gender = 'Gender';
  static const male = 'Male';
  static const female = 'Female';
  static const other = 'Other';
  static const guardianName = 'Guardian name';
  static const guardianRelation = 'Relationship with patient';
  static const doctor = 'Consulting Doctor';
  static const reasonForVisit = 'Reason for visit (optional)';
  static const deskConsentText =
      'Patient agrees to the clinic storing their details';
  static const addPatientButton = 'Add patient';
  static const checkInButton = 'Check in';
  static const addAnotherPatient = 'Add another';
  static const viewQueue = 'View queue';
  static const editDetails = 'Edit details';
  static const returningPatientFound = 'Returning patient details loaded';
  static const onlineBookingFound = 'Online booking found today';
  static const alreadyInQueueSameDoctor =
      'Patient is already in queue with this doctor';
  static const openInQueue = 'Open in queue';
  static const alreadyInQueueOtherDoctor =
      'Already in queue with Dr. {doctor}. Add for Dr. {newDoctor} as well?';
  static const patientAddedSuccess = 'Patient registered successfully!';
  static const tokenAssigned = 'Token #{token} assigned';
  static const waitingCount = '{count} waiting';

  // Screen 2: Queue
  static const queueTitle = 'Today\'s Patient Queue';
  static const dateYesterday = 'Yesterday';
  static const dateToday = 'Today';
  static const dateTomorrow = 'Tomorrow';
  static const allDoctors = 'All doctors';
  static const allStatuses = 'All';
  static const statusBooked = 'Booked';
  static const statusWaiting = 'Waiting';
  static const statusInConsultation = 'In consultation';
  static const statusCompleted = 'Completed';
  static const statusCancelled = 'Cancelled';
  static const statusNoShow = 'No show';
  static const tagOnline = 'Online';
  static const tagWalkIn = 'Walk-in';
  static const markUrgent = 'Mark urgent';
  static const markNoShow = 'Mark no-show';
  static const cancelAppointment = 'Cancel visit';
  static const callPatient = 'Call';
  static const createBill = 'Create bill';
  static const emptyQueueTitle = 'No patients for this date';
  static const emptyQueueAction = 'Add walk-in patient';
  static const cancellationReasonPrompt = 'Select or type cancellation reason';
  static const urgentBadge = 'URGENT';

  // Screen 3: Billing
  static const billingTitle = 'Billing & Payments';
  static const totalBilled = 'Total Billed';
  static const totalCollected = 'Collected';
  static const totalPending = 'Pending';
  static const cash = 'Cash';
  static const upi = 'UPI';
  static const card = 'Card';
  static const statusPaid = 'Paid';
  static const paymentPending = 'Pending';
  static const createBillButton = 'Create bill';
  static const addItem = 'Add item';
  static const addMedicinesFromPrescription = 'Add medicines from prescription';
  static const billSavedSuccess = 'Bill created successfully!';
  static const paymentRecordedSuccess = 'Payment recorded successfully!';
  static const registrationFeeNotice = 'First visit registration fee included';
  static const registrationFeeAlreadyBilled =
      'Registration fee already billed for this patient';
  static const emptyBillsTitle = 'No bills for this date';
  static const paidBillLocked =
      'Paid bills are locked. Contact admin for adjustments.';

  // Screen 4: Surgeries
  static const surgeriesTitle = 'Surgical Procedures';
  static const tabNeedsDate = 'Needs date';
  static const tabUpcoming = 'Upcoming';
  static const tabPast = 'Past';
  static const procedureName = 'Procedure name';
  static const procedureType = 'Type of procedure';
  static const surgeryDate = 'Date of surgery';
  static const location = 'Location';
  static const notes = 'Notes (optional)';
  static const addSurgeryButton = 'Add surgery';
  static const pickDateButton = 'Schedule date';
  static const surgeryScheduledSuccess = 'Surgery scheduled successfully!';
  static const conflictingSurgeryWarning =
      'Warning: Another surgery is scheduled for this doctor, date, and location.';
  static const markCompleted = 'Mark completed';
  static const emptySurgeriesTitle = 'No surgeries found in this category';

  // Screen 5: Profile & Settings
  static const profileTitle = 'Receptionist Profile & Settings';
  static const myDetails = 'My details';
  static const role = 'Role';
  static const mobile = 'Mobile';
  static const staffId = 'Staff ID';
  static const preferences = 'Preferences';
  static const language = 'Language';
  static const defaultDoctor = 'Default doctor for registration';
  static const rememberLastUsed = 'Remember last used';
  static const notifications = 'Alerts & Sounds';
  static const notifyNewBookings = 'Sound alert for new online bookings';
  static const notifyNewBills = 'Sound alert for incoming doctor bills';
  static const printing = 'Printing Preferences';
  static const paperSize = 'Paper size';
  static const includeLogo = 'Include clinic logo on prints';
  static const testPrint = 'Test print';
  static const smsTemplates = 'SMS Templates';
  static const resetToDefault = 'Reset to default';
  static const clinicDetails = 'Clinic details';
  static const endOfDayReport = 'End-of-day report';
  static const copySummary = 'Copy summary';
  static const logOut = 'Log out';
  static const clearLocalData = 'Clear local test data';
  static const clearDataConfirm =
      'Are you sure you want to clear all in-memory test data?';
}
