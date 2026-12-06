import 'package:flutter_test/flutter_test.dart';
import 'package:tc_aa_slaughterhouse/services/document_verifier.dart';

void main() {
  // Sample OCR texts modeled on real Philippine LGU / abattoir certificates
  const barangayCertText = '''
    Republic of the Philippines
    Province of Albay
    City of Tabaco
    BARANGAY BUANG
    OFFICE OF THE PUNONG BARANGAY
    BARANGAY CERTIFICATE
    TO WHOM IT MAY CONCERN:
    This is to certify that Juan Dela Cruz is a bonafide resident of Purok 2,
    Barangay Buang, Tabaco City, Albay. Issued upon request for legal purposes.
  ''';

  // Exact text from the user's screenshot (Barangay-issued Business Certificate)
  const barangayBusinessCertText = '''
    Republic of the Philippines
    Province of Capiz
    CITY OF ROXAS
    BARANGAY DINGINAN
    OFFICE OF THE PUNONG BARANGAY
    BUSINESS CERTIFICATE
    TO WHOM IT MAY CONCERN:
    Hereby certify that Arturo R. Rengan, the owner of RENGAN'S Furniture started his
    business last November 11, 2013 and is still going now.
    This certification is being issued upon the request of the said interested party for
    BUSINESS PERMIT purposes only.
    Punong Barangay
  ''';

  const mayorsBusinessPermitText = '''
    Republic of the Philippines
    City of Tabaco
    Office of the City Mayor
    Business Permits and Licensing Office (BPLO)
    MAYOR'S PERMIT / BUSINESS PERMIT
    Permit to Operate Meat Stall #12, Tabaco City Public Market
  ''';

  const proofOfOwnershipText = '''
    Republic of the Philippines
    City of Tabaco
    Office of the City Treasurer
    CERTIFICATE OF OWNERSHIP OF LARGE CATTLE
    This certifies that Pedro Santos is the lawful owner of one (1) Cattle
    with official brand mark JB10 and registered livestock credentials.
  ''';

  const vetHealthCertText = '''
    Republic of the Philippines
    City of Tabaco
    Office of the City Veterinarian
    VETERINARY HEALTH CERTIFICATE
    This is to certify that the livestock examined by Dr. Maria Reyes, DVM (PRC #12345)
    is healthy and free from contagious and communicable animal disease.
  ''';

  const randomPhotoText = 'Hello world test';

  group('DocumentVerifier strict 4x4 certificate matrix', () {
    test('Target: Barangay Certificate approves ONLY Barangay Certificate', () {
      expect(
        DocumentVerifier.classifyOcrText(barangayCertText, 'Barangay Certificate').isValid,
        isTrue,
      );
      // Must REJECT the Barangay-issued Business Certificate from screenshot!
      final bizCertRes = DocumentVerifier.classifyOcrText(
        barangayBusinessCertText,
        'Barangay Certificate',
      );
      expect(bizCertRes.isValid, isFalse);
      expect(bizCertRes.message, contains('Business Certificate / Permit'));

      expect(
        DocumentVerifier.classifyOcrText(mayorsBusinessPermitText, 'Barangay Certificate').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(proofOfOwnershipText, 'Barangay Certificate').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(vetHealthCertText, 'Barangay Certificate').isValid,
        isFalse,
      );
    });

    test('Target: Business Permit approves Business Permit & Business Certificate, rejects others', () {
      expect(
        DocumentVerifier.classifyOcrText(mayorsBusinessPermitText, 'Business Permit').isValid,
        isTrue,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayBusinessCertText, 'Business Permit').isValid,
        isTrue,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayCertText, 'Business Permit').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(proofOfOwnershipText, 'Business Permit').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(vetHealthCertText, 'Business Permit').isValid,
        isFalse,
      );
    });

    test('Target: Proof of Ownership approves ONLY Proof of Ownership', () {
      expect(
        DocumentVerifier.classifyOcrText(proofOfOwnershipText, 'Proof of Ownership').isValid,
        isTrue,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayCertText, 'Proof of Ownership').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayBusinessCertText, 'Proof of Ownership').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(mayorsBusinessPermitText, 'Proof of Ownership').isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(vetHealthCertText, 'Proof of Ownership').isValid,
        isFalse,
      );
    });

    test('Target: Veterinary Health Certificate approves ONLY Veterinary Health Certificate', () {
      const slot = 'Health certificate from veterinarian(optional)';
      expect(
        DocumentVerifier.classifyOcrText(vetHealthCertText, slot).isValid,
        isTrue,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayCertText, slot).isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(barangayBusinessCertText, slot).isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(mayorsBusinessPermitText, slot).isValid,
        isFalse,
      );
      expect(
        DocumentVerifier.classifyOcrText(proofOfOwnershipText, slot).isValid,
        isFalse,
      );
    });

    test('Rejects non-document / random short text across all slots', () {
      for (final slot in [
        'Barangay Certificate',
        'Business Permit',
        'Proof of Ownership',
        'Health certificate from veterinarian(optional)',
      ]) {
        expect(DocumentVerifier.classifyOcrText(randomPhotoText, slot).isValid, isFalse);
      }
    });

    test('autoClassifyOcrText distinguishes Proof of Ownership vs Veterinary Health Certificate', () {
      const bookingAllowed = [
        'Proof of Ownership',
        'Health certificate from veterinarian(optional)',
      ];
      final ownRes = DocumentVerifier.autoClassifyOcrText(proofOfOwnershipText, bookingAllowed);
      expect(ownRes.isValid, isTrue);
      expect(ownRes.detectedType, 'Proof of Ownership');

      final vetRes = DocumentVerifier.autoClassifyOcrText(vetHealthCertText, bookingAllowed);
      expect(vetRes.isValid, isTrue);
      expect(vetRes.detectedType, 'Health certificate from veterinarian(optional)');

      // Barangay Certificate is NOT in bookingAllowed (already permanent on file) -> rejected cleanly
      final brgyRes = DocumentVerifier.autoClassifyOcrText(barangayCertText, bookingAllowed);
      expect(brgyRes.isValid, isFalse);
      expect(brgyRes.detectedType, isNull);

      // Random photo -> rejected cleanly
      final randRes = DocumentVerifier.autoClassifyOcrText(randomPhotoText, bookingAllowed);
      expect(randRes.isValid, isFalse);
      expect(randRes.detectedType, isNull);
    });
  });
}
