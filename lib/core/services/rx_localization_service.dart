/// Centralized Rx Localization Engine for ILAR Clinic Prescriptions.
/// 
/// Translates English clinical section headers, timings, vitals labels, dosage
/// frequencies, meal directions, advice, and follow-up notices into the target
/// language:
/// - Tamil (தமிழ் - 'ta')
/// - Hindi (हिन्दी - 'hi')
/// - Malayalam (മലയാളം - 'ml')
/// - Telugu (తెలుగు - 'te')
/// - Kannada (ಕನ್ನಡ - 'kn')
/// - English ('en')
/// 
/// Strictly preserves:
/// 1. Medicine brand names & strengths (e.g., Tab. Paracetamol 650mg, Pantop 40mg)
/// 2. Numeric values (e.g., 1-0-1, 5 days, 120/80 mmHg, dates, phone numbers)
class RxLocalizationService {
  RxLocalizationService._();

  static bool isTamil(String code) => code.toLowerCase() == 'ta';
  static bool isHindi(String code) => code.toLowerCase() == 'hi';
  static bool isMalayalam(String code) => code.toLowerCase() == 'ml';
  static bool isTelugu(String code) => code.toLowerCase() == 'te';
  static bool isKannada(String code) => code.toLowerCase() == 'kn';

  // ── 1. Top Timing Banner ──────────────────────────────────────────────────
  static String translateTimingBanner(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return 'நேரம் : திங்கள் - சனி : காலை: 10.00 am - 1.00 pm  |  மாலை: 6.30 pm - 8.30 pm';
      case 'hi':
        return 'समय : सोमवार - शनिवार : सुबह: 10.00 am - 1.00 pm  |  शाम: 6.30 pm - 8.30 pm';
      case 'ml':
        return 'സമയം : തിങ്കൾ - ശനി : രാവിലെ: 10.00 am - 1.00 pm  |  വൈകുന്നേരം: 6.30 pm - 8.30 pm';
      case 'te':
        return 'సమయం : సోమవారం - శనివారం : ఉదయం: 10.00 am - 1.00 pm  |  సాయంత్రం: 6.30 pm - 8.30 pm';
      case 'kn':
        return 'ಸಮಯ : ಸೋಮವಾರ - ಶನಿವಾರ : ಬೆಳಿಗ್ಗೆ: 10.00 am - 1.00 pm  |  ಸಂಜೆ: 6.30 pm - 8.30 pm';
      default:
        return 'Timing : Monday - Saturday : Morning: 10.00 am - 1.00 pm  |  Evening: 6.30 pm - 8.30 pm';
    }
  }

  // ── 2. Clinic Tagline & Appointment Desk ──────────────────────────────────
  static String translateClinicTagline(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return 'முழுமையான பெண்கள் மற்றும் எலும்பியல் வெளிநோயாளி சிகிச்சை';
      case 'hi':
        return 'समग्र महिला एवं हड्डी रोग बाह्यरोगी चिकित्सा';
      case 'ml':
        return 'സ്ത്രീകളുടെയും അസ്ഥിരോഗങ്ങളുടെയും സമഗ്ര ഔട്ട്പേഷ്യന്റ് പരിചരണം';
      case 'te':
        return 'సమగ్ర మహిళా మరియు ఎముకల ఔట్ పేషెంట్ సంరక్షణ';
      case 'kn':
        return 'ಸಮಗ್ರ ಮಹಿಳಾ ಮತ್ತು ಮೂಳೆ ಹೊರರೋಗಿ ಆರೈಕೆ';
      default:
        return 'A Holistic Women And Ortho Outpatient Care';
    }
  }

  static String translateAppointmentPrefix(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return 'முன்பதிவு மூலம் :';
      case 'hi':
        return 'अपॉइंटमेंट द्वारा :';
      case 'ml':
        return 'മുൻകൂട്ടി ബുക്ക് ചെയ്ത് :';
      case 'te':
        return 'అపాయింట్‌మెంట్ ద్వారా :';
      case 'kn':
        return 'ನೇಮಕಾತಿಯ ಮೂಲಕ :';
      default:
        return 'By Appointment :';
    }
  }

  // ── 3. Demographics & Gender ──────────────────────────────────────────────
  static String translateGender(String gender, String languageCode) {
    final g = gender.trim().toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (g == 'male') return 'ஆண்';
        if (g == 'female') return 'பெண்';
        return 'மற்றவை';
      case 'hi':
        if (g == 'male') return 'पुरुष';
        if (g == 'female') return 'महिला';
        return 'अन्य';
      case 'ml':
        if (g == 'male') return 'പുരുഷൻ';
        if (g == 'female') return 'സ്ത്രീ';
        return 'മറ്റുള്ളവ';
      case 'te':
        if (g == 'male') return 'పురుషుడు';
        if (g == 'female') return 'స్త్రీ';
        return 'ఇతర';
      case 'kn':
        if (g == 'male') return 'ಪುರುಷ';
        if (g == 'female') return 'ಮಹಿಳೆ';
        return 'ಇತರೆ';
      default:
        return gender;
    }
  }

  static String translateAge(String ageStr, String languageCode) {
    if (ageStr.isEmpty) return '';
    final digits = ageStr.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return ageStr;

    switch (languageCode.toLowerCase()) {
      case 'ta':
        return '$digits வயது';
      case 'hi':
        return '$digits वर्ष';
      case 'ml':
        return '$digits വയസ്സ്';
      case 'te':
        return '$digits సం.';
      case 'kn':
        return '$digits ವರ್ಷ';
      default:
        return '$digits yrs';
    }
  }

  static String translateAdultOrChild(bool isAdult, String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return isAdult ? 'பெரியவர்' : 'குழந்தை';
      case 'hi':
        return isAdult ? 'वयस्क' : 'बच्चा';
      case 'ml':
        return isAdult ? 'മുതിർന്നയാൾ' : 'കുട്ടി';
      case 'te':
        return isAdult ? 'వయోజనుడు' : 'పిల్లవాడు';
      case 'kn':
        return isAdult ? 'ವಯಸ್ಕ' : 'ಮಗು';
      default:
        return isAdult ? 'Adult' : 'Child';
    }
  }

  // ── 4. Vitals Labels ──────────────────────────────────────────────────────
  static String translateVitalLabel(String key, String languageCode) {
    final k = key.toUpperCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        switch (k) {
          case 'BP':
            return 'இரத்த அழுத்தம் (BP)';
          case 'PULSE':
            return 'நாடித் துடிப்பு (Pulse)';
          case 'SPO2':
            return 'ஆக்சிஜன் (SpO2)';
          case 'TEMP':
            return 'உடல் வெப்பநிலை (Temp)';
          case 'WT':
            return 'உடல் எடை (Wt)';
          default:
            return key;
        }
      case 'hi':
        switch (k) {
          case 'BP':
            return 'रक्तचाप (BP)';
          case 'PULSE':
            return 'नाड़ी (Pulse)';
          case 'SPO2':
            return 'ऑक्सीजन (SpO2)';
          case 'TEMP':
            return 'तापमान (Temp)';
          case 'WT':
            return 'वजन (Wt)';
          default:
            return key;
        }
      case 'ml':
        switch (k) {
          case 'BP':
            return 'രക്തസമ്മർദ്ദം (BP)';
          case 'PULSE':
            return 'നാഡിമിടിപ്പ് (Pulse)';
          case 'SPO2':
            return 'ഓക്സിജൻ (SpO2)';
          case 'TEMP':
            return 'ശരീര താപനില (Temp)';
          case 'WT':
            return 'ഭാരം (Wt)';
          default:
            return key;
        }
      case 'te':
        switch (k) {
          case 'BP':
            return 'రక్తపోటు (BP)';
          case 'PULSE':
            return 'నాడి (Pulse)';
          case 'SPO2':
            return 'ఆక్సిజన్ (SpO2)';
          case 'TEMP':
            return 'ఉష్ణోగ్రత (Temp)';
          case 'WT':
            return 'బరువు (Wt)';
          default:
            return key;
        }
      case 'kn':
        switch (k) {
          case 'BP':
            return 'ರಕ್ತದೊತ್ತಡ (BP)';
          case 'PULSE':
            return 'ನಾಡಿ ಮಿಡಿತ (Pulse)';
          case 'SPO2':
            return 'ಆಮ್ಲಜನಕ (SpO2)';
          case 'TEMP':
            return 'ತಾಪಮಾನ (Temp)';
          case 'WT':
            return 'ತೂಕ (Wt)';
          default:
            return key;
        }
      default:
        return key;
    }
  }

  // ── 5. Clinical Examination Titles ────────────────────────────────────────
  static String translateSectionTitle(String title, String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (title.contains('Examination')) return 'மருத்துவ பரிசோதனை மற்றும் விவரங்கள்';
        if (title.contains('Medications')) return '℞ பரிந்துரைக்கப்பட்ட மருந்துகள்';
        if (title.contains('Investigations')) return 'பரிந்துரைக்கப்பட்ட பரிசோதனைகள் (Labs / Scans)';
        if (title.contains('Procedure Advised')) return 'பரிந்துரைக்கப்பட்ட செயல்முறை:';
        if (title.contains('Advice')) return 'மருத்துவர் ஆலோசனை / உணவு முறை:';
        return title;
      case 'hi':
        if (title.contains('Examination')) return 'चिकित्सीय परीक्षण एवं निष्कर्ष';
        if (title.contains('Medications')) return '℞ निर्धारित दवाएं';
        if (title.contains('Investigations')) return 'जांच सलाह (Labs / Scans)';
        if (title.contains('Procedure Advised')) return 'सुझाव प्रक्रिया:';
        if (title.contains('Advice')) return 'चिकित्सक सलाह / आहार:';
        return title;
      case 'ml':
        if (title.contains('Examination')) return 'ക്ലിനിക്കൽ പരിശോധനയും കണ്ടെത്തലുകളും';
        if (title.contains('Medications')) return '℞ നിർദ്ദേശിച്ച മരുന്നുകൾ';
        if (title.contains('Investigations')) return 'നിർദ്ദേശിച്ച പരിശോധനകൾ (Labs / Scans)';
        if (title.contains('Procedure Advised')) return 'നിർദ്ദേശിച്ച ചികിത്സാ രീതി:';
        if (title.contains('Advice')) return 'ഡോക്ടറുടെ നിർദ്ദേശം / ആഹാരരീതി:';
        return title;
      case 'te':
        if (title.contains('Examination')) return 'క్లినికల్ పరీక్ష మరియు వివరాలు';
        if (title.contains('Medications')) return '℞ సూచించిన మందులు';
        if (title.contains('Investigations')) return 'పరిశోధనల సలహా (Labs / Scans)';
        if (title.contains('Procedure Advised')) return 'సిఫార్సు చేయబడిన విధానం:';
        if (title.contains('Advice')) return 'వైద్యుల సలహా / ఆహారం:';
        return title;
      case 'kn':
        if (title.contains('Examination')) return 'ವೈದ್ಯಕೀಯ ಪರೀಕ್ಷೆ ಮತ್ತು ವಿವರಗಳು';
        if (title.contains('Medications')) return '℞ ಸೂಚಿಸಲಾದ ಔಷಧಿಗಳು';
        if (title.contains('Investigations')) return 'ತಪಾಸಣಾ ಸಲಹೆ (Labs / Scans)';
        if (title.contains('Procedure Advised')) return 'ಸೂಚಿಸಲಾದ ಚಿಕಿತ್ಸಾ ವಿಧಾನ:';
        if (title.contains('Advice')) return 'ವೈದ್ಯರ ಸಲಹೆ / ಆಹಾರ ಪದ್ಧತಿ:';
        return title;
      default:
        return title;
    }
  }

  static String translateClinicalLabel(String label, String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        switch (label) {
          case 'Complaints:':
            return 'புகார்கள் / அறிகுறிகள்:';
          case 'Diagnosis:':
            return 'நோய் கண்டறிதல்:';
          case 'Findings:':
            return 'மருத்துவக் கண்டுபிடிப்புகள்:';
          case 'Joint:':
            return 'மூட்டு பரிசோதனை:';
          case 'ROM:':
            return 'அசைவுத்திறன் (ROM):';
          case 'Tenderness: Present':
            return 'வலி / மென்மை: உள்ளது';
          case 'Swelling: Present':
            return 'வீக்கம்: உள்ளது';
          case 'Obstetrics:':
            return 'மகப்பேறு விவரங்கள்:';
          case 'Medical History:':
            return 'மருத்துவ வரலாறு:';
          case 'Surgical History:':
            return 'அறுவை சிகிச்சை வரலாறு:';
          case 'Family History:':
            return 'குடும்ப மருத்துவ வரலாறு:';
          case 'Menstrual History:':
            return 'மாதவிடாய் வரலாறு:';
          case 'Obstetric History:':
            return 'மகப்பேறு வரலாறு:';
          default:
            return label;
        }
      case 'hi':
        switch (label) {
          case 'Complaints:':
            return 'लक्षण / शिकायतें:';
          case 'Diagnosis:':
            return 'निदान (Diagnosis):';
          case 'Findings:':
            return 'जांच रिपोर्ट:';
          case 'Joint:':
            return 'जोड़ परीक्षण:';
          case 'ROM:':
            return 'गतिशीलता (ROM):';
          case 'Tenderness: Present':
            return 'दर्द / संवेदनशीलता: मौजूद';
          case 'Swelling: Present':
            return 'सूजन: मौजूद';
          case 'Obstetrics:':
            return 'प्रसूति विवरण:';
          case 'Medical History:':
            return 'पिछला मेडिकल इतिहास:';
          case 'Surgical History:':
            return 'सर्जिकल इतिहास:';
          case 'Family History:':
            return 'पारिवारिक इतिहास:';
          case 'Menstrual History:':
            return 'मासिक धर्म इतिहास:';
          case 'Obstetric History:':
            return 'प्रसूति इतिहास:';
          default:
            return label;
        }
      case 'ml':
        switch (label) {
          case 'Complaints:':
            return 'രോഗലക്ഷണങ്ങൾ / പരാതികൾ:';
          case 'Diagnosis:':
            return 'രോഗനിർണ്ണയം (Diagnosis):';
          case 'Findings:':
            return 'പരിശോധനാ ഫലങ്ങൾ:';
          case 'Joint:':
            return 'സന്ധി പരിശോധന:';
          case 'ROM:':
            return 'ചലനശേഷി (ROM):';
          case 'Tenderness: Present':
            return 'വേദന: ഉണ്ട്';
          case 'Swelling: Present':
            return 'നീർവീക്കം: ഉണ്ട്';
          case 'Obstetrics:':
            return 'പ്രസവ വിവരങ്ങൾ:';
          case 'Medical History:':
            return 'മുൻകാല രോഗവിവരങ്ങൾ:';
          case 'Surgical History:':
            return 'ശസ്ത്രക്രിയാ വിവരങ്ങൾ:';
          case 'Family History:':
            return 'കുടുംബ രോഗവിവരങ്ങൾ:';
          case 'Menstrual History:':
            return 'ആർത്തവ വിവരങ്ങൾ:';
          case 'Obstetric History:':
            return 'പ്രസവ ചരിത്രം:';
          default:
            return label;
        }
      case 'te':
        switch (label) {
          case 'Complaints:':
            return 'లక్షణాలు / సమస్యలు:';
          case 'Diagnosis:':
            return 'వ్యాధి నిర్ధారణ:';
          case 'Findings:':
            return 'క్లినికల్ ఫలితాలు:';
          case 'Joint:':
            return 'కీళ్ల పరీక్ష:';
          case 'ROM:':
            return 'కదలిక పరిధి (ROM):';
          case 'Tenderness: Present':
            return 'నొప్పి: ఉంది';
          case 'Swelling: Present':
            return 'వాపు: ఉంది';
          case 'Obstetrics:':
            return 'ప్రసూతి వివరాలు:';
          case 'Medical History:':
            return 'వైద్య చరిత్ర:';
          case 'Surgical History:':
            return 'శస్త్రచికిత్స చరిత్ర:';
          case 'Family History:':
            return 'కుటుంబ చరిత్ర:';
          case 'Menstrual History:':
            return 'రుతుక్రమ చరిత్ర:';
          case 'Obstetric History:':
            return 'ప్రసూతి చరిత్ర:';
          default:
            return label;
        }
      case 'kn':
        switch (label) {
          case 'Complaints:':
            return 'ಲಕ್ಷಣಗಳು / ದೂರುಗಳು:';
          case 'Diagnosis:':
            return 'ರೋಗನಿರ್ಣಯ (Diagnosis):';
          case 'Findings:':
            return 'ಪರೀಕ್ಷಾ ಫಲಿತಾಂಶಗಳು:';
          case 'Joint:':
            return 'ಕೀಲು ಪರೀಕ್ಷೆ:';
          case 'ROM:':
            return 'ಚಲನಶೀಲತೆ (ROM):';
          case 'Tenderness: Present':
            return 'ನೋವು / ಸ್ಪರ್ಶವೇದನೆ: ಇದೆ';
          case 'Swelling: Present':
            return 'ಊತ: ಇದೆ';
          case 'Obstetrics:':
            return 'ಪ್ರಸೂತಿ ವಿವರಗಳು:';
          case 'Medical History:':
            return 'ಹಿಂದಿನ ವೈದ್ಯಕೀಯ ಇತಿಹಾಸ:';
          case 'Surgical History:':
            return 'ಶಸ್ತ್ರಚಿಕಿತ್ಸಾ ಇತಿಹಾಸ:';
          case 'Family History:':
            return 'ಕುಟುಂಬದ ಆರೋಗ್ಯ ಇತಿಹಾಸ:';
          case 'Menstrual History:':
            return 'ಮುಟ್ಟಿನ ಇತಿಹಾಸ:';
          case 'Obstetric History:':
            return 'ಪ್ರಸೂತಿ ಇತಿಹಾಸ:';
          default:
            return label;
        }
      default:
        return label;
    }
  }

  // ── 6. Medication Table Headers ───────────────────────────────────────────
  static String translateTableHeader(String header, String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        switch (header) {
          case 'Medicine':
            return 'மருந்து பெயர்';
          case 'Dose':
            return 'அளவு / முறை';
          case 'Timing':
            return 'உட்கொள்ளும் நேரம்';
          case 'Days':
            return 'நாட்கள்';
          default:
            return header;
        }
      case 'hi':
        switch (header) {
          case 'Medicine':
            return 'दवा का नाम';
          case 'Dose':
            return 'खुराक / समय';
          case 'Timing':
            return 'सेवन का समय';
          case 'Days':
            return 'दिन';
          default:
            return header;
        }
      case 'ml':
        switch (header) {
          case 'Medicine':
            return 'മരുന്നിന്റെ പേര്';
          case 'Dose':
            return 'അളവ് / തവണ';
          case 'Timing':
            return 'കഴിക്കേണ്ട സമയം';
          case 'Days':
            return 'ദിവസങ്ങൾ';
          default:
            return header;
        }
      case 'te':
        switch (header) {
          case 'Medicine':
            return 'మందు పేరు';
          case 'Dose':
            return 'మోతాదు / సమయం';
          case 'Timing':
            return 'తీసుకునే సమయం';
          case 'Days':
            return 'రోజులు';
          default:
            return header;
        }
      case 'kn':
        switch (header) {
          case 'Medicine':
            return 'ಔಷಧಿಯ ಹೆಸರು';
          case 'Dose':
            return 'ಪ್ರಮಾಣ / ಬಾರಿ';
          case 'Timing':
            return 'ಸೇವಿಸುವ ಸಮಯ';
          case 'Days':
            return 'ದಿನಗಳು';
          default:
            return header;
        }
      default:
        return header;
    }
  }

  // ── 7. Dosage Forms (Tab, Cap, Syp, Inj, etc.) ────────────────────────────
  static String translateForm(String form, String languageCode) {
    final clean = form.replaceAll('.', '').trim().toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (clean == 'tab' || clean == 'tablet') return 'மாத்திரை (Tab.)';
        if (clean == 'cap' || clean == 'capsule') return 'கேப்சூல் (Cap.)';
        if (clean == 'syp' || clean == 'syrup') return 'சிரப் (Syp.)';
        if (clean == 'inj' || clean == 'injection') return 'ஊசி (Inj.)';
        if (clean == 'oint' || clean == 'ointment') return 'களிம்பு (Oint.)';
        if (clean == 'gel') return 'ஜெல் (Gel)';
        if (clean == 'drops') return 'சொட்டு மருந்து (Drops)';
        if (clean == 'spray') return 'ஸ்ப்ரே (Spray)';
        if (clean == 'cream') return 'கிரீம் (Cream)';
        return form;
      case 'hi':
        if (clean == 'tab' || clean == 'tablet') return 'गोली (Tab.)';
        if (clean == 'cap' || clean == 'capsule') return 'कैप्सूल (Cap.)';
        if (clean == 'syp' || clean == 'syrup') return 'सिरप (Syp.)';
        if (clean == 'inj' || clean == 'injection') return 'इंजेक्शन (Inj.)';
        if (clean == 'oint' || clean == 'ointment') return 'मरहम (Oint.)';
        if (clean == 'gel') return 'जेल (Gel)';
        if (clean == 'drops') return 'ड्रॉप्स (Drops)';
        if (clean == 'spray') return 'स्प्रे (Spray)';
        if (clean == 'cream') return 'क्रीम (Cream)';
        return form;
      case 'ml':
        if (clean == 'tab' || clean == 'tablet') return 'ഗുളിക (Tab.)';
        if (clean == 'cap' || clean == 'capsule') return 'ക്യാപ്സ്യൂൾ (Cap.)';
        if (clean == 'syp' || clean == 'syrup') return 'സിറപ്പ് (Syp.)';
        if (clean == 'inj' || clean == 'injection') return 'ഇഞ്ചക്ഷൻ (Inj.)';
        if (clean == 'oint' || clean == 'ointment') return 'ലേപം (Oint.)';
        if (clean == 'gel') return 'ജെൽ (Gel)';
        if (clean == 'drops') return 'ഡ്രോപ്സ് (Drops)';
        if (clean == 'spray') return 'സ്പ്രേ (Spray)';
        if (clean == 'cream') return 'ക്രീം (Cream)';
        return form;
      case 'te':
        if (clean == 'tab' || clean == 'tablet') return 'మాత్ర (Tab.)';
        if (clean == 'cap' || clean == 'capsule') return 'క్యాప్సూల్ (Cap.)';
        if (clean == 'syp' || clean == 'syrup') return 'సిరప్ (Syp.)';
        if (clean == 'inj' || clean == 'injection') return 'ఇంజక్షన్ (Inj.)';
        if (clean == 'oint' || clean == 'ointment') return 'ఆయింట్‌మెంట్ (Oint.)';
        if (clean == 'gel') return 'జెల్ (Gel)';
        if (clean == 'drops') return 'చుక్కలు (Drops)';
        if (clean == 'spray') return 'స్ప్రే (Spray)';
        if (clean == 'cream') return 'క్రీమ్ (Cream)';
        return form;
      case 'kn':
        if (clean == 'tab' || clean == 'tablet') return 'ಮಾತ್ರೆ (Tab.)';
        if (clean == 'cap' || clean == 'capsule') return 'ಕ್ಯಾಪ್ಸೂಲ್ (Cap.)';
        if (clean == 'syp' || clean == 'syrup') return 'ಸಿರಪ್ (Syp.)';
        if (clean == 'inj' || clean == 'injection') return 'ಇಂಜೆಕ್ಷನ್ (Inj.)';
        if (clean == 'oint' || clean == 'ointment') return 'ಮುಲಾಮು (Oint.)';
        if (clean == 'gel') return 'ಜೆಲ್ (Gel)';
        if (clean == 'drops') return 'ಹನಿಗಳು (Drops)';
        if (clean == 'spray') return 'ಸ್ಪ್ರೇ (Spray)';
        if (clean == 'cream') return 'ಕ್ರೀಮ್ (Cream)';
        return form;
      default:
        return form;
    }
  }

  // ── 8. Dosage Frequencies ─────────────────────────────────────────────────
  // Numeric patterns like '1-0-1', '0-1-0', '1-1-1' stay intact in all languages!
  static String translateFrequency(String freq, String languageCode) {
    final trimmed = freq.trim();

    final isPureNumericPattern = RegExp(r'^[0-9]+(-[0-9]+)+$').hasMatch(trimmed);
    if (isPureNumericPattern) {
      return trimmed;
    }

    final lower = trimmed.toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (lower.contains('once daily') || lower == 'od' || lower == 'once a day') {
          return 'ஒரு வேளை மட்டும் (Once daily)';
        }
        if (lower.contains('twice daily') || lower == 'bd' || lower == 'twice a day') {
          return 'இரு வேளை (Twice daily)';
        }
        if (lower.contains('thrice daily') || lower == 'tds' || lower == 'tid' || lower == 'thrice a day') {
          return 'மூன்று வேளை (Thrice daily)';
        }
        if (lower.contains('four times') || lower == 'qid') {
          return 'நான்கு வேளை (Four times a day)';
        }
        if (lower.contains('sos') || lower.contains('as needed') || lower.contains('when required')) {
          return 'தேவைப்படும் போது மட்டும் (SOS)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('night only')) {
          return 'இரவில் மட்டும் (Bedtime)';
        }
        return trimmed;
      case 'hi':
        if (lower.contains('once daily') || lower == 'od' || lower == 'once a day') {
          return 'दिन में एक बार (Once daily)';
        }
        if (lower.contains('twice daily') || lower == 'bd' || lower == 'twice a day') {
          return 'दिन में दो बार (Twice daily)';
        }
        if (lower.contains('thrice daily') || lower == 'tds' || lower == 'tid' || lower == 'thrice a day') {
          return 'दिन में तीन बार (Thrice daily)';
        }
        if (lower.contains('four times') || lower == 'qid') {
          return 'दिन में चार बार (Four times a day)';
        }
        if (lower.contains('sos') || lower.contains('as needed') || lower.contains('when required')) {
          return 'ज़रूरत पड़ने पर (SOS)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('night only')) {
          return 'सोते समय (Bedtime)';
        }
        return trimmed;
      case 'ml':
        if (lower.contains('once daily') || lower == 'od' || lower == 'once a day') {
          return 'ദിവസത്തിൽ ഒരിക്കൽ (Once daily)';
        }
        if (lower.contains('twice daily') || lower == 'bd' || lower == 'twice a day') {
          return 'ദിവസത്തിൽ രണ്ട് തവണ (Twice daily)';
        }
        if (lower.contains('thrice daily') || lower == 'tds' || lower == 'tid' || lower == 'thrice a day') {
          return 'ദിവസത്തിൽ മൂന്ന് തവണ (Thrice daily)';
        }
        if (lower.contains('four times') || lower == 'qid') {
          return 'ദിവസത്തിൽ നാല് തവണ (Four times a day)';
        }
        if (lower.contains('sos') || lower.contains('as needed') || lower.contains('when required')) {
          return 'ആവശ്യമുള്ളപ്പോൾ മാത്രം (SOS)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('night only')) {
          return 'കിടക്കുന്നതിന് മുൻപ് (Bedtime)';
        }
        return trimmed;
      case 'te':
        if (lower.contains('once daily') || lower == 'od' || lower == 'once a day') {
          return 'రోజుకు ఒకసారి (Once daily)';
        }
        if (lower.contains('twice daily') || lower == 'bd' || lower == 'twice a day') {
          return 'రోజుకు రెండుసార్లు (Twice daily)';
        }
        if (lower.contains('thrice daily') || lower == 'tds' || lower == 'tid' || lower == 'thrice a day') {
          return 'రోజుకు మూడుసార్లు (Thrice daily)';
        }
        if (lower.contains('four times') || lower == 'qid') {
          return 'రోజుకు నాలుగుసార్లు (Four times a day)';
        }
        if (lower.contains('sos') || lower.contains('as needed') || lower.contains('when required')) {
          return 'అవసరమైనప్పుడు (SOS)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('night only')) {
          return 'పడుకునే ముందు (Bedtime)';
        }
        return trimmed;
      case 'kn':
        if (lower.contains('once daily') || lower == 'od' || lower == 'once a day') {
          return 'ದಿನಕ್ಕೆ ಒಂದು ಬಾರಿ (Once daily)';
        }
        if (lower.contains('twice daily') || lower == 'bd' || lower == 'twice a day') {
          return 'ದಿನಕ್ಕೆ ಎರಡು ಬಾರಿ (Twice daily)';
        }
        if (lower.contains('thrice daily') || lower == 'tds' || lower == 'tid' || lower == 'thrice a day') {
          return 'ದಿನಕ್ಕೆ ಮೂರು ಬಾರಿ (Thrice daily)';
        }
        if (lower.contains('four times') || lower == 'qid') {
          return 'ದಿನಕ್ಕೆ ನಾಲ್ಕು ಬಾರಿ (Four times a day)';
        }
        if (lower.contains('sos') || lower.contains('as needed') || lower.contains('when required')) {
          return 'ಅಗತ್ಯವಿದ್ದಾಗ ಮಾತ್ರ (SOS)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('night only')) {
          return 'ಮಲಗುವ ಮುನ್ನ (Bedtime)';
        }
        return trimmed;
      default:
        return trimmed;
    }
  }

  // ── 9. Meal Directions / Timings ──────────────────────────────────────────
  static String translateTiming(String timing, String languageCode) {
    final lower = timing.trim().toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (lower.contains('after food') || lower.contains('after meals') || lower == 'pc') {
          return 'உணவுக்கு பின் (After food)';
        }
        if (lower.contains('before food') || lower.contains('before meals') || lower == 'ac') {
          return 'உணவுக்கு முன் (Before food)';
        }
        if (lower.contains('empty stomach')) {
          return 'வெறும் வயிற்றில் (Empty stomach)';
        }
        if (lower.contains('with food') || lower.contains('with meals')) {
          return 'உணவுடன் (With food)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('at night')) {
          return 'படுக்கைக்கு முன் (At bedtime)';
        }
        return timing;
      case 'hi':
        if (lower.contains('after food') || lower.contains('after meals') || lower == 'pc') {
          return 'भोजन के बाद (After food)';
        }
        if (lower.contains('before food') || lower.contains('before meals') || lower == 'ac') {
          return 'भोजन से पहले (Before food)';
        }
        if (lower.contains('empty stomach')) {
          return 'खाली पेट (Empty stomach)';
        }
        if (lower.contains('with food') || lower.contains('with meals')) {
          return 'भोजन के साथ (With food)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('at night')) {
          return 'सोते समय (At bedtime)';
        }
        return timing;
      case 'ml':
        if (lower.contains('after food') || lower.contains('after meals') || lower == 'pc') {
          return 'ഭക്ഷണത്തിന് ശേഷം (After food)';
        }
        if (lower.contains('before food') || lower.contains('before meals') || lower == 'ac') {
          return 'ഭക്ഷണത്തിന് മുൻപ് (Before food)';
        }
        if (lower.contains('empty stomach')) {
          return 'വെറും വയറ്റിൽ (Empty stomach)';
        }
        if (lower.contains('with food') || lower.contains('with meals')) {
          return 'ഭക്ഷണത്തോടൊപ്പം (With food)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('at night')) {
          return 'കിടക്കുന്നതിന് മുൻപ് (At bedtime)';
        }
        return timing;
      case 'te':
        if (lower.contains('after food') || lower.contains('after meals') || lower == 'pc') {
          return 'భోజనం తర్వాత (After food)';
        }
        if (lower.contains('before food') || lower.contains('before meals') || lower == 'ac') {
          return 'భోజనానికి ముందు (Before food)';
        }
        if (lower.contains('empty stomach')) {
          return 'ఖాళీ కడుపుతో (Empty stomach)';
        }
        if (lower.contains('with food') || lower.contains('with meals')) {
          return 'భోజనంతో పాటు (With food)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('at night')) {
          return 'పడుకునే ముందు (At bedtime)';
        }
        return timing;
      case 'kn':
        if (lower.contains('after food') || lower.contains('after meals') || lower == 'pc') {
          return 'ಊಟದ ನಂತರ (After food)';
        }
        if (lower.contains('before food') || lower.contains('before meals') || lower == 'ac') {
          return 'ಊಟಕ್ಕೆ ಮುಂಚೆ (Before food)';
        }
        if (lower.contains('empty stomach')) {
          return 'ಖಾಲಿ ಹೊಟ್ಟೆಯಲ್ಲಿ (Empty stomach)';
        }
        if (lower.contains('with food') || lower.contains('with meals')) {
          return 'ಊಟದ ಜೊತೆ (With food)';
        }
        if (lower.contains('bedtime') || lower == 'hs' || lower.contains('at night')) {
          return 'ಮಲಗುವ ಮುನ್ನ (At bedtime)';
        }
        return timing;
      default:
        return timing;
    }
  }

  // ── 10. Common Investigations Advised ─────────────────────────────────────
  static String translateInvestigation(String inv, String languageCode) {
    final lower = inv.toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (lower.contains('cbc') || lower.contains('complete blood')) {
          return 'முழு இரத்த அணுக்கள் பரிசோதனை (CBC)';
        }
        if (lower.contains('sugar') || lower.contains('fbs') || lower.contains('ppbs') || lower.contains('hba1c')) {
          return 'இரத்த சர்க்கரை அளவு ($inv)';
        }
        if (lower.contains('lipid')) return 'கொழுப்பு பரிசோதனை (Lipid Profile)';
        if (lower.contains('thyroid') || lower.contains('tsh')) return 'தைராய்டு பரிசோதனை (Thyroid / TSH)';
        if (lower.contains('lft') || lower.contains('liver')) return 'கல்லீரல் செயல்பாடு பரிசோதனை (LFT)';
        if (lower.contains('rft') || lower.contains('kft') || lower.contains('kidney')) {
          return 'சிறுநீரக செயல்பாடு பரிசோதனை (KFT)';
        }
        if (lower.contains('urine')) return 'சிறுநீர் பரிசோதனை (Urine Routine)';
        if (lower.contains('x-ray') || lower.contains('xray')) return 'எக்ஸ்-ரே ($inv)';
        if (lower.contains('mri')) return 'எம்.ஆர்.ஐ ஸ்கேன் ($inv)';
        if (lower.contains('ct scan')) return 'சி.டி ஸ்கேன் ($inv)';
        if (lower.contains('usg') || lower.contains('ultrasound')) return 'அல்ட்ராசவுண்ட் ஸ்கேன் ($inv)';
        return inv;
      case 'hi':
        if (lower.contains('cbc') || lower.contains('complete blood')) {
          return 'खून की पूरी जांच (CBC)';
        }
        if (lower.contains('sugar') || lower.contains('fbs') || lower.contains('ppbs')) {
          return 'रक्त शर्करा स्तर ($inv)';
        }
        if (lower.contains('x-ray') || lower.contains('xray')) return 'एक्स-रे ($inv)';
        if (lower.contains('mri')) return 'एमआरआई स्कैन ($inv)';
        if (lower.contains('ct scan')) return 'सीटी स्कैन ($inv)';
        if (lower.contains('usg') || lower.contains('ultrasound')) return 'अल्ट्रासाउंड ($inv)';
        return inv;
      case 'ml':
        if (lower.contains('cbc') || lower.contains('complete blood')) {
          return 'രക്തകോശ പരിശോധന (CBC)';
        }
        if (lower.contains('sugar') || lower.contains('fbs') || lower.contains('ppbs')) {
          return 'രക്തത്തിലെ പഞ്ചസാരയുടെ അളവ് ($inv)';
        }
        if (lower.contains('x-ray') || lower.contains('xray')) return 'എക്സ്-റേ ($inv)';
        if (lower.contains('mri')) return 'എം.ആർ.ഐ സ്കാൻ ($inv)';
        if (lower.contains('ct scan')) return 'സി.ടി സ്കാൻ ($inv)';
        if (lower.contains('usg') || lower.contains('ultrasound')) return 'അൾട്രാസൗണ്ട് ($inv)';
        return inv;
      case 'te':
        if (lower.contains('cbc') || lower.contains('complete blood')) {
          return 'రక్త కణాల పరీక్ష (CBC)';
        }
        if (lower.contains('sugar') || lower.contains('fbs') || lower.contains('ppbs')) {
          return 'రక్తంలో చక్కెర స్థాయి ($inv)';
        }
        if (lower.contains('x-ray') || lower.contains('xray')) return 'ఎక్స్-రే ($inv)';
        if (lower.contains('mri')) return 'ఎం.ఆర్.ఐ స్కాన్ ($inv)';
        if (lower.contains('ct scan')) return 'సి.టి స్కాన్ ($inv)';
        if (lower.contains('usg') || lower.contains('ultrasound')) return 'అల్ట్రాసౌండ్ ($inv)';
        return inv;
      case 'kn':
        if (lower.contains('cbc') || lower.contains('complete blood')) {
          return 'ಸಂಪೂರ್ಣ ರಕ್ತ ಪರೀಕ್ಷೆ (CBC)';
        }
        if (lower.contains('sugar') || lower.contains('fbs') || lower.contains('ppbs') || lower.contains('hba1c')) {
          return 'ರಕ್ತದ ಸಕ್ಕರೆ ಪ್ರಮಾಣ ($inv)';
        }
        if (lower.contains('x-ray') || lower.contains('xray')) return 'ಎಕ್ಸ್-ರೇ ($inv)';
        if (lower.contains('mri')) return 'ಎಂ.ಆರ್.ಐ ಸ್ಕ್ಯಾನ್ ($inv)';
        if (lower.contains('ct scan')) return 'ಸಿ.ಟಿ ಸ್ಕ್ಯಾನ್ ($inv)';
        if (lower.contains('usg') || lower.contains('ultrasound')) return 'ಅಲ್ಟ್ರಾಸೌಂಡ್ ($inv)';
        return inv;
      default:
        return inv;
    }
  }

  // ── 11. Common Clinical Advice & Diet Instructions ────────────────────────
  static String translateAdvice(String advice, String languageCode) {
    final lower = advice.toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (lower.contains('avoid climbing stairs')) {
          return 'படிக்கட்டுகளில் ஏறுவதை தவிர்க்கவும் (Avoid climbing stairs)';
        }
        if (lower.contains('avoid sitting cross-legged') || lower.contains('cross legged')) {
          return 'சம்மணம் இட்டு அமர்வதை தவிர்க்கவும் (Avoid sitting cross-legged)';
        }
        if (lower.contains('avoid squatting')) {
          return 'கால் மடித்து உட்காருவதை தவிர்க்கவும் (Avoid squatting)';
        }
        if (lower.contains('drink plenty of water')) {
          return 'அதிக அளவு தண்ணீர் அருந்தவும் (Drink plenty of water)';
        }
        if (lower.contains('hot water') || lower.contains('fermentation')) {
          return 'வெந்நீர் ஒத்தடம் கொடுக்கவும் (Hot water fermentation)';
        }
        if (lower.contains('ice pack')) {
          return 'ஐஸ் ஒத்தடம் கொடுக்கவும் (Ice pack)';
        }
        return advice;
      case 'hi':
        if (lower.contains('avoid climbing stairs')) {
          return 'सीढ़ियां चढ़ने से बचें (Avoid climbing stairs)';
        }
        if (lower.contains('avoid sitting cross-legged')) {
          return 'पालथी मारकर बैठने से बचें (Avoid sitting cross-legged)';
        }
        if (lower.contains('avoid squatting')) {
          return 'उकडू बैठने से बचें (Avoid squatting)';
        }
        if (lower.contains('drink plenty of water')) {
          return 'भरपूर पानी पिएं (Drink plenty of water)';
        }
        if (lower.contains('hot water') || lower.contains('fermentation')) {
          return 'गर्म पानी की सिकाई करें (Hot water fermentation)';
        }
        return advice;
      case 'ml':
        if (lower.contains('avoid climbing stairs')) {
          return 'പടികൾ കയറുന്നത് ഒഴിവാക്കുക (Avoid climbing stairs)';
        }
        if (lower.contains('avoid sitting cross-legged')) {
          return 'ചമ്രം പടിഞ്ഞിരിക്കുന്നത് ഒഴിവാക്കുക (Avoid sitting cross-legged)';
        }
        if (lower.contains('avoid squatting')) {
          return 'തറയിൽ ഇരിക്കുന്നത് ഒഴിവാക്കുക (Avoid squatting)';
        }
        if (lower.contains('drink plenty of water')) {
          return 'ധാരാളം വെള്ളം കുടിക്കുക (Drink plenty of water)';
        }
        if (lower.contains('hot water') || lower.contains('fermentation')) {
          return 'ചൂടുവെള്ളം വച്ച് ചൂടുപിടിക്കുക (Hot water fermentation)';
        }
        return advice;
      case 'te':
        if (lower.contains('avoid climbing stairs')) {
          return 'మెట్లు ఎక్కడం మానుకోండి (Avoid climbing stairs)';
        }
        if (lower.contains('avoid sitting cross-legged')) {
          return 'నేలపై కూర్చోవడం మానుకోండి (Avoid sitting cross-legged)';
        }
        if (lower.contains('drink plenty of water')) {
          return 'తగినంత నీరు త్రాగాలి (Drink plenty of water)';
        }
        if (lower.contains('hot water') || lower.contains('fermentation')) {
          return 'వేడి నీటి కాపడం పెట్టండి (Hot water fermentation)';
        }
        return advice;
      case 'kn':
        if (lower.contains('avoid climbing stairs')) {
          return 'ಮೆಟ್ಟಿಲುಗಳನ್ನು ಹತ್ತುವುದನ್ನು ತಪ್ಪಿಸಿ (Avoid climbing stairs)';
        }
        if (lower.contains('avoid sitting cross-legged')) {
          return 'ಚಕ್ಕಲಮಕ್ಕಲ ಹಾಕಿ ಕುಳಿತುಕೊಳ್ಳುವುದನ್ನು ತಪ್ಪಿಸಿ (Avoid sitting cross-legged)';
        }
        if (lower.contains('avoid squatting')) {
          return 'ನೆಲದ ಮೇಲೆ ಕುಳಿತುಕೊಳ್ಳುವುದನ್ನು ತಪ್ಪಿಸಿ (Avoid squatting)';
        }
        if (lower.contains('drink plenty of water')) {
          return 'ಹೆಚ್ಚು ನೀರು ಕುಡಿಯಿರಿ (Drink plenty of water)';
        }
        if (lower.contains('hot water') || lower.contains('fermentation')) {
          return 'ಬಿಸಿ ನೀರಿನ ಶಾಖ ಕೊಡಿ (Hot water fermentation)';
        }
        if (lower.contains('ice pack')) {
          return 'ಐಸ್ ಪ್ಯಾಕ್ ಇಡಿ (Ice pack)';
        }
        return advice;
      default:
        return advice;
    }
  }

  // ── 12. Follow-Up Notice ──────────────────────────────────────────────────
  static String translateFollowUp(String followUpText, String languageCode) {
    final lower = followUpText.trim().toLowerCase();
    switch (languageCode.toLowerCase()) {
      case 'ta':
        if (lower.contains('review after')) {
          final daysMatch = RegExp(r'\d+').firstMatch(followUpText);
          final days = daysMatch != null ? daysMatch.group(0) : '';
          return 'அடுத்த மறுபரிசோதனை: $days நாட்களுக்குப் பிறகு';
        }
        return 'அடுத்த மறுபரிசோதனை தேதி: $followUpText';
      case 'hi':
        if (lower.contains('review after')) {
          final daysMatch = RegExp(r'\d+').firstMatch(followUpText);
          final days = daysMatch != null ? daysMatch.group(0) : '';
          return 'अगली समीक्षा: $days दिनों के बाद';
        }
        return 'अगली समीक्षा तिथि: $followUpText';
      case 'ml':
        if (lower.contains('review after')) {
          final daysMatch = RegExp(r'\d+').firstMatch(followUpText);
          final days = daysMatch != null ? daysMatch.group(0) : '';
          return 'അടുത്ത പരിശോധന: $days ദിവസങ്ങൾക്ക് ശേഷം';
        }
        return 'അടുത്ത പരിശോധന തീയതി: $followUpText';
      case 'te':
        if (lower.contains('review after')) {
          final daysMatch = RegExp(r'\d+').firstMatch(followUpText);
          final days = daysMatch != null ? daysMatch.group(0) : '';
          return 'తదుపరి సమీక్ష: $days రోజుల తర్వాత';
        }
        return 'తదుపరి సమీక్ష తేదీ: $followUpText';
      case 'kn':
        if (lower.contains('review after')) {
          final daysMatch = RegExp(r'\d+').firstMatch(followUpText);
          final days = daysMatch != null ? daysMatch.group(0) : '';
          return 'ಮುಂದಿನ ತಪಾಸಣೆ: $days ದಿನಗಳ ನಂತರ';
        }
        return 'ಮುಂದಿನ ತಪಾಸಣೆ ದಿನಾಂಕ: $followUpText';
      default:
        if (lower.contains('review after')) {
          return followUpText;
        }
        return 'Next follow-up: $followUpText';
    }
  }

  // ── 13. Digital Signature & Misc ──────────────────────────────────────────
  static String translateDigitallySigned(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return 'டிஜிட்டல் கையொப்பமிடப்பட்டது (Digitally Signed)';
      case 'hi':
        return 'डिजिटल रूप से हस्ताक्षरित (Digitally Signed)';
      case 'ml':
        return 'ഡിജിറ്റലായി ഒപ്പിട്ടത് (Digitally Signed)';
      case 'te':
        return 'డిజిటల్ సంతకం చేయబడింది (Digitally Signed)';
      case 'kn':
        return 'ಡಿಜಿಟಲ್ ಸಹಿ ಮಾಡಲಾಗಿದೆ (Digitally Signed)';
      default:
        return 'Digitally Signed';
    }
  }

  static String translateTentativeDate(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return 'உத்தேச தேதி :';
      case 'hi':
        return 'संभावित तिथि :';
      case 'ml':
        return 'സാധ്യതാ തീയതി :';
      case 'te':
        return 'తాత్కాలిక తేదీ :';
      case 'kn':
        return 'ತಾತ್ಕಾಲಿಕ ದಿನಾಂಕ :';
      default:
        return 'Tentative Date :';
    }
  }
}
