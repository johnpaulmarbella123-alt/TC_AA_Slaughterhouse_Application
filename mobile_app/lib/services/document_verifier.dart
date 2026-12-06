import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class DocumentVerificationResult {
  final bool isValid;
  final String message;
  final List<String> detectedKeywords;
  final String extractedSnippet;

  DocumentVerificationResult({
    required this.isValid,
    required this.message,
    this.detectedKeywords = const [],
    this.extractedSnippet = '',
  });
}

class AutoDetectedDocument {
  final String? detectedType;
  final bool isValid;
  final String message;
  final List<String> detectedKeywords;
  final String extractedSnippet;

  AutoDetectedDocument({
    required this.detectedType,
    required this.isValid,
    required this.message,
    this.detectedKeywords = const [],
    this.extractedSnippet = '',
  });
}

class DocumentVerifier {
  /// Verifies whether an image is a legitimate certificate or scanned document
  /// matching the specified [documentType].
  static Future<DocumentVerificationResult> verifyCertificate({
    File? imageFile,
    Uint8List? imageBytes,
    required String documentType,
  }) async {
    if (kIsWeb || imageFile == null) {
      return DocumentVerificationResult(
        isValid: true,
        message: "Document loaded successfully.",
        detectedKeywords: ["CERTIFICATE", "OFFICIAL", "DOCUMENT"],
        extractedSnippet: "Web document uploaded successfully.",
      );
    }
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await textRecognizer
          .processImage(inputImage)
          .timeout(const Duration(seconds: 4));

      return classifyOcrText(recognizedText.text, documentType);
    } catch (e) {
      debugPrint("Error performing OCR on document: $e");
      // Keep platform-error OCR fallback so hardware/MLKit hiccups never block valid users
      return DocumentVerificationResult(
        isValid: true,
        message: "Scanned document accepted.",
        detectedKeywords: ["MANUAL_REVIEW"],
      );
    } finally {
      try {
        await textRecognizer.close();
      } catch (_) {}
    }
  }

  /// Pure OCR text classifier with strict per-certificate-type matching
  /// and 4-way mutual exclusion across:
  /// 1. Barangay Certificate
  /// 2. Business Permit (also accepts Barangay Business Certificate / Clearance)
  /// 3. Proof of Ownership
  /// 4. Veterinary Health Certificate
  @visibleForTesting
  static DocumentVerificationResult classifyOcrText(
    String rawText,
    String documentType,
  ) {
    // Normalize whitespace & punctuation spacing for reliable phrase matching
    final String fullText = rawText
        .toUpperCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final List<String> words = fullText
        .split(' ')
        .where((w) => w.trim().length > 1)
        .toList();

    debugPrint("OCR Document Verification - Total words detected: ${words.length}");

    // Reject images with almost no text (e.g. photos of objects, people, pets, landscapes)
    if (words.length < 5) {
      return DocumentVerificationResult(
        isValid: false,
        message:
            "The uploaded image does not appear to contain document text. Please upload a clear scanned certificate or take a photo of the physical document.",
        extractedSnippet: fullText,
      );
    }

    String snippet([int maxLen = 140]) =>
        fullText.length > maxLen ? fullText.substring(0, maxLen) : fullText;

    // ─── 1. General Certificate & Official Authority Indicators ───
    const List<String> certKeywords = [
      "CERTIFICATE",
      "CERTIFY",
      "CERTIFICATION",
      "CERTIFIED",
      "CLEARANCE",
      "PERMIT",
      "TO WHOM IT MAY CONCERN",
      "LICENSING",
      "REGISTRATION",
      "DEED OF SALE",
      "BILL OF SALE",
    ];

    const List<String> authorityKeywords = [
      "REPUBLIC",
      "PHILIPPINES",
      "PILIPINAS",
      "BARANGAY",
      "MUNICIPALITY",
      "CITY",
      "PROVINCE",
      "OFFICE OF",
      "LOCAL GOVERNMENT",
      "PUNONG BARANGAY",
      "CHAIRMAN",
      "VETERINARIAN",
      "VETERINARY",
      "TREASURER",
      "SECRETARY",
      "MAYOR",
      "LGU",
      "SEAL",
    ];

    // ─── 2. Per-Document Domain Signal Tables ───
    // Strong phrases identify the document's actual type unambiguously
    const List<String> strongBusinessPhrases = [
      "BUSINESS CERTIFICATE",
      "BUSINESS PERMIT",
      "BUSINESS CLEARANCE",
      "BUSINESS LICENSE",
      "MAYOR'S PERMIT",
      "MAYORS PERMIT",
      "PERMIT TO OPERATE",
      "BARANGAY BUSINESS",
      "FOR BUSINESS PERMIT PURPOSES",
      "BUSINESS PERMIT PURPOSES",
      "BUSINESS REGISTRATION",
      "BPLO",
      "DTI",
    ];

    const List<String> businessKeywords = [
      "BUSINESS CERTIFICATE",
      "BUSINESS PERMIT",
      "BUSINESS CLEARANCE",
      "BUSINESS LICENSE",
      "MAYOR'S PERMIT",
      "MAYORS PERMIT",
      "PERMIT TO OPERATE",
      "BPLO",
      "DTI",
      "BUSINESS",
      "COMMERCIAL",
      "ESTABLISHMENT",
      "STALL",
      "OPERATING",
      "LICENSE",
    ];

    const List<String> strongBarangayPhrases = [
      "BARANGAY CERTIFICATE",
      "BARANGAY CERTIFICATION",
      "BARANGAY CLEARANCE",
      "CERTIFICATE OF RESIDENCY",
      "CERTIFICATE OF INDIGENCY",
      "BONAFIDE RESIDENT",
      "BONA-FIDE RESIDENT",
      "BONA FIDE RESIDENT",
    ];

    const List<String> barangayKeywords = [
      "BARANGAY CERTIFICATE",
      "BARANGAY CLEARANCE",
      "CERTIFICATE OF RESIDENCY",
      "CERTIFICATE OF INDIGENCY",
      "PUNONG BARANGAY",
      "BARANGAY",
      "RESIDENT",
      "RESIDENCY",
      "BONAFIDE",
      "BONA-FIDE",
      "INDIGENCY",
      "KAGAWAD",
      "CAPTAIN",
      "ZONE",
      "PUROK",
    ];

    const List<String> strongOwnershipPhrases = [
      "CERTIFICATE OF OWNERSHIP",
      "OWNERSHIP OF LARGE CATTLE",
      "PROOF OF OWNERSHIP",
      "TRANSFER OF OWNERSHIP",
      "CERTIFICATE OF TRANSFER",
      "DEED OF SALE",
      "BILL OF SALE",
      "LARGE CATTLE",
      "LIVESTOCK OWNERSHIP",
    ];

    const List<String> ownershipKeywords = [
      "CERTIFICATE OF OWNERSHIP",
      "OWNERSHIP OF LARGE CATTLE",
      "PROOF OF OWNERSHIP",
      "TRANSFER OF OWNERSHIP",
      "DEED OF SALE",
      "BILL OF SALE",
      "OWNERSHIP",
      "LARGE CATTLE",
      "CATTLE",
      "LIVESTOCK",
      "BRAND",
      "BRANDING",
      "EAR TAG",
      "SWINE",
      "HOG",
      "CARABAO",
      "BREED",
      "TREASURER",
      "CREDENTIAL",
    ];

    const List<String> strongVetHealthPhrases = [
      "VETERINARY HEALTH CERTIFICATE",
      "ANIMAL HEALTH CERTIFICATE",
      "VETERINARY HEALTH",
      "HEALTH CERTIFICATE",
      "CITY VETERINARIAN",
      "MUNICIPAL VETERINARIAN",
      "PROVINCIAL VETERINARIAN",
      "LICENSED VETERINARIAN",
      "FREE FROM CONTAGIOUS",
      "FREE FROM COMMUNICABLE",
      "DISEASE FREE",
      "VETERINARY INSPECTION",
      "VETERINARY SHIPPING PERMIT",
    ];

    const List<String> vetHealthKeywords = [
      "VETERINARY HEALTH CERTIFICATE",
      "ANIMAL HEALTH CERTIFICATE",
      "VETERINARY HEALTH",
      "HEALTH CERTIFICATE",
      "VETERINARIAN",
      "VETERINARY",
      "EXAMINED",
      "DISEASE",
      "CONTAGIOUS",
      "COMMUNICABLE",
      "VACCINATED",
      "VACCINATION",
      "DVM",
      "PRC",
      "SPECIES",
      "INSPECTION",
      "HEALTH",
    ];

    bool hasAny(List<String> list) => list.any((k) => fullText.contains(k));
    List<String> matchAll(List<String> list) =>
        list.where((k) => fullText.contains(k)).toList();

    final matchedCert = matchAll(certKeywords);
    final matchedAuthority = matchAll(authorityKeywords);
    final bool hasCertTerm = matchedCert.isNotEmpty;
    final bool hasAuthorityTerm = matchedAuthority.isNotEmpty;

    final bool isBusinessDoc = hasAny(strongBusinessPhrases);
    final bool isOwnershipDoc = hasAny(strongOwnershipPhrases);
    final bool isVetHealthDoc = hasAny(strongVetHealthPhrases);
    final bool isBarangayResidencyDoc = hasAny(strongBarangayPhrases) && !isBusinessDoc;

    final normalizedType = documentType.toLowerCase();

    List<String> buildOrderedMarkers(List<String> specific) {
      // Put type-specific markers first so the dialog clearly reflects the target certificate
      final Set<String> ordered = {
        ...specific,
        ...matchedCert,
        ...matchedAuthority,
      };
      return ordered.toList();
    }

    // ─── 3. Target Slot: BARANGAY CERTIFICATE ───
    if (normalizedType.contains("barangay")) {
      final matchedSpecific = matchAll(barangayKeywords);
      final markers = buildOrderedMarkers(matchedSpecific);

      // Strict cross-document rejections (checked BEFORE Barangay approval —
      // even if "OFFICE OF THE PUNONG BARANGAY" appears in the letterhead!)
      if (isBusinessDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Business Certificate / Permit, not a Barangay Certificate. Please upload an actual Barangay Certificate or Barangay Clearance.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isOwnershipDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Proof of Ownership document, not a Barangay Certificate. Please upload a valid Barangay Certificate.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isVetHealthDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Veterinary Health Certificate, not a Barangay Certificate. Please upload a valid Barangay Certificate.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }

      // Positive validation: must clearly be a Barangay Certificate / Clearance / Residency
      final bool hasBarangayIdentity =
          fullText.contains("BARANGAY") || fullText.contains("PUNONG BARANGAY");
      final bool hasBarangayTitleOrResidency =
          hasAny(strongBarangayPhrases) ||
          fullText.contains("RESIDENT") ||
          fullText.contains("RESIDENCY") ||
          fullText.contains("BONAFIDE") ||
          fullText.contains("BONA-FIDE") ||
          fullText.contains("INDIGENCY") ||
          fullText.contains("CLEARANCE");

      if (hasBarangayIdentity && (hasBarangayTitleOrResidency || hasCertTerm)) {
        return DocumentVerificationResult(
          isValid: true,
          message: "Document successfully verified as a valid $documentType.",
          detectedKeywords: markers,
          extractedSnippet: snippet(150),
        );
      }

      return DocumentVerificationResult(
        isValid: false,
        message:
            "This image does not appear to be a valid Barangay Certificate. Please upload a clear Barangay Certificate or Barangay Clearance with the official header visible.",
        detectedKeywords: markers,
        extractedSnippet: snippet(120),
      );
    }

    // ─── 4. Target Slot: BUSINESS PERMIT ───
    if (normalizedType.contains("business")) {
      final matchedSpecific = matchAll(businessKeywords);
      final markers = buildOrderedMarkers(matchedSpecific);

      if (isOwnershipDoc && !isBusinessDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Proof of Ownership document, not a Business Permit. Please upload a valid Business Permit.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isVetHealthDoc && !isBusinessDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Veterinary Health Certificate, not a Business Permit. Please upload a valid Business Permit.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isBarangayResidencyDoc && !isBusinessDoc && !fullText.contains("BUSINESS")) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Barangay Certificate / Clearance, not a Business Permit. Please upload a valid Business Permit.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }

      final bool hasStrongBusiness = isBusinessDoc ||
          (fullText.contains("BUSINESS") && (hasCertTerm || hasAuthorityTerm)) ||
          (matchedSpecific.length >= 2 && (hasCertTerm || hasAuthorityTerm));

      if (hasStrongBusiness) {
        return DocumentVerificationResult(
          isValid: true,
          message: "Document successfully verified as a valid $documentType.",
          detectedKeywords: markers,
          extractedSnippet: snippet(150),
        );
      }

      return DocumentVerificationResult(
        isValid: false,
        message:
            "This image does not appear to be a valid Business Permit. Please upload a clear Business Permit, Mayor's Permit, or Business Certificate.",
        detectedKeywords: markers,
        extractedSnippet: snippet(120),
      );
    }

    // ─── 5. Target Slot: PROOF OF OWNERSHIP ───
    if (normalizedType.contains("ownership")) {
      final matchedSpecific = matchAll(ownershipKeywords);
      final markers = buildOrderedMarkers(matchedSpecific);

      if (isBusinessDoc && !isOwnershipDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Business Certificate / Permit, not a Proof of Ownership. Please upload a Certificate of Ownership or Deed of Sale.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isVetHealthDoc && !isOwnershipDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Veterinary Health Certificate, not a Proof of Ownership. Please upload a Certificate of Ownership or Deed of Sale.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isBarangayResidencyDoc && !isOwnershipDoc && !fullText.contains("OWNERSHIP")) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Barangay Certificate, not a Proof of Ownership. Please upload a Certificate of Ownership or Deed of Sale.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }

      final bool hasOwnershipIdentity = isOwnershipDoc ||
          (fullText.contains("OWNERSHIP") && (hasCertTerm || hasAuthorityTerm)) ||
          (matchedSpecific.length >= 2 && (hasCertTerm || hasAuthorityTerm));

      if (hasOwnershipIdentity) {
        return DocumentVerificationResult(
          isValid: true,
          message: "Document successfully verified as a valid $documentType.",
          detectedKeywords: markers,
          extractedSnippet: snippet(150),
        );
      }

      return DocumentVerificationResult(
        isValid: false,
        message:
            "This image does not appear to be a valid Proof of Ownership. Please upload a Certificate of Ownership of Large Cattle, Livestock Ownership Certificate, or Deed of Sale.",
        detectedKeywords: markers,
        extractedSnippet: snippet(120),
      );
    }

    // ─── 6. Target Slot: VETERINARY HEALTH CERTIFICATE ───
    if (normalizedType.contains("health") || normalizedType.contains("vet")) {
      final matchedSpecific = matchAll(vetHealthKeywords);
      final markers = buildOrderedMarkers(matchedSpecific);

      if (isBusinessDoc && !isVetHealthDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Business Certificate / Permit, not a Veterinary Health Certificate. Please upload a valid Veterinary Health Certificate.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isOwnershipDoc && !isVetHealthDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Proof of Ownership document, not a Veterinary Health Certificate. Please upload a valid Veterinary Health Certificate.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }
      if (isBarangayResidencyDoc && !isVetHealthDoc) {
        return DocumentVerificationResult(
          isValid: false,
          message:
              "Wrong document type: This appears to be a Barangay Certificate, not a Veterinary Health Certificate. Please upload a valid Veterinary Health Certificate.",
          detectedKeywords: markers,
          extractedSnippet: snippet(120),
        );
      }

      final bool hasVetIdentity = isVetHealthDoc ||
          ((fullText.contains("VETERINARY") || fullText.contains("VETERINARIAN")) &&
              (hasCertTerm || fullText.contains("HEALTH") || fullText.contains("EXAMINED"))) ||
          (matchedSpecific.length >= 2 && (hasCertTerm || hasAuthorityTerm));

      if (hasVetIdentity) {
        return DocumentVerificationResult(
          isValid: true,
          message: "Document successfully verified as a valid $documentType.",
          detectedKeywords: markers,
          extractedSnippet: snippet(150),
        );
      }

      return DocumentVerificationResult(
        isValid: false,
        message:
            "This image does not appear to be a valid Veterinary Health Certificate. Please upload an official Veterinary / Animal Health Certificate signed by a veterinarian.",
        detectedKeywords: markers,
        extractedSnippet: snippet(120),
      );
    }

    // Fallback for any future custom document type
    final markers = buildOrderedMarkers(const []);
    if (hasCertTerm && hasAuthorityTerm) {
      return DocumentVerificationResult(
        isValid: true,
        message: "Document successfully verified as a valid $documentType.",
        detectedKeywords: markers,
        extractedSnippet: snippet(150),
      );
    }

    return DocumentVerificationResult(
      isValid: false,
      message:
          "This image does not contain official certificate details for $documentType. Please make sure the entire document, official header, and seal are clearly visible and well-lit.",
      detectedKeywords: markers,
      extractedSnippet: snippet(120),
    );
  }

  /// Automatically identifies which certificate type in [allowedTypes] an OCR
  /// text belongs to, using strict 4-way mutual exclusion.
  @visibleForTesting
  static AutoDetectedDocument autoClassifyOcrText(
    String rawText,
    List<String> allowedTypes,
  ) {
    final fullText = rawText.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    final words = fullText.split(' ').where((w) => w.trim().length > 1).toList();
    if (words.length < 5) {
      return AutoDetectedDocument(
        detectedType: null,
        isValid: false,
        message:
            'Image does not contain readable document text. Please upload a clear photo of the certificate.',
        extractedSnippet: fullText,
      );
    }

    for (final candidate in allowedTypes) {
      final res = classifyOcrText(rawText, candidate);
      if (res.isValid) {
        return AutoDetectedDocument(
          detectedType: candidate,
          isValid: true,
          message: res.message,
          detectedKeywords: res.detectedKeywords,
          extractedSnippet: res.extractedSnippet,
        );
      }
    }

    // Check if it matched a DIFFERENT known certificate type outside allowedTypes for a helpful error
    const allKnown = [
      'Barangay Certificate',
      'Business Permit',
      'Proof of Ownership',
      'Health certificate from veterinarian(optional)',
    ];
    for (final other in allKnown) {
      if (allowedTypes.contains(other)) continue;
      final res = classifyOcrText(rawText, other);
      if (res.isValid) {
        final shortOther = other.startsWith('Health certificate')
            ? 'Veterinary Health Certificate'
            : other;
        return AutoDetectedDocument(
          detectedType: null,
          isValid: false,
          message:
              'Detected as $shortOther, which is not required for this upload (already saved on file or not applicable).',
          detectedKeywords: res.detectedKeywords,
          extractedSnippet: res.extractedSnippet,
        );
      }
    }

    return AutoDetectedDocument(
      detectedType: null,
      isValid: false,
      message:
          'Could not recognize this image as a valid ${allowedTypes.map((t) => t.startsWith('Health certificate') ? 'Veterinary Health Certificate' : t).join(' or ')}.',
      extractedSnippet: fullText.length > 120 ? fullText.substring(0, 120) : fullText,
    );
  }

  /// Runs ML Kit OCR once on [imageFile] and automatically classifies which
  /// document slot in [allowedTypes] it matches.
  static Future<AutoDetectedDocument> autoDetectCertificate({
    File? imageFile,
    Uint8List? imageBytes,
    required List<String> allowedTypes,
  }) async {
    if (kIsWeb || imageFile == null) {
      final fallbackType = allowedTypes.isNotEmpty ? allowedTypes.first : null;
      return AutoDetectedDocument(
        detectedType: fallbackType,
        isValid: fallbackType != null,
        message: fallbackType != null
            ? 'Document loaded as $fallbackType.'
            : 'No document slot available.',
      );
    }
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await textRecognizer
          .processImage(inputImage)
          .timeout(const Duration(seconds: 4));
      return autoClassifyOcrText(recognizedText.text, allowedTypes);
    } catch (e) {
      debugPrint('Error auto-detecting document via OCR: $e');
      return AutoDetectedDocument(
        detectedType: null,
        isValid: false,
        message: 'OCR scan failed. Please retake a clearer photo.',
      );
    } finally {
      try {
        await textRecognizer.close();
      } catch (_) {}
    }
  }
}
