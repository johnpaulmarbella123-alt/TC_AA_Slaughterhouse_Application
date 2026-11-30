import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/document_verifier.dart';

/// Shows the Document Resubmission modal bottom sheet for a `doc_rejected` request.
/// Returns `true` if the customer successfully resubmitted the rejected documents.
Future<bool> showResubmitDocumentsSheet(
  BuildContext context, {
  required Map<String, dynamic> request,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ResubmitDocumentsSheet(request: request),
  );
  return res == true;
}

class _ResubmitDocumentsSheet extends StatefulWidget {
  final Map<String, dynamic> request;
  const _ResubmitDocumentsSheet({required this.request});

  @override
  State<_ResubmitDocumentsSheet> createState() => _ResubmitDocumentsSheetState();
}

class _ResubmitDocumentsSheetState extends State<_ResubmitDocumentsSheet> {
  final supabase = Supabase.instance.client;
  final Map<String, String> _uploadedUrls = {};
  final Set<String> _uploadingKeys = {};
  bool _isSubmitting = false;

  late final List<({String dbKey, String scannerType, String label})> _slots;

  @override
  void initState() {
    super.initState();
    final isBarangay =
        (widget.request['request_type'] ?? '').toString().toLowerCase() == 'barangay';
    final rawRej = widget.request['rejected_documents'];
    final rejectedSet = rawRej is List
        ? rawRej.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet()
        : <String>{};

    final allPossible = <({String dbKey, String scannerType, String label})>[
      if (isBarangay)
        (
          dbKey: 'barangay_certificate',
          scannerType: 'Barangay Certificate',
          label: 'Barangay Certificate',
        )
      else
        (
          dbKey: 'business_permit',
          scannerType: 'Business Permit',
          label: 'Business Permit',
        ),
      (
        dbKey: 'proof_of_ownership',
        scannerType: 'Proof of Ownership',
        label: 'Proof of Ownership',
      ),
      if (rejectedSet.contains('vet_certificate'))
        (
          dbKey: 'vet_certificate',
          scannerType: 'Health certificate from veterinarian(optional)',
          label: 'Veterinary Health Certificate',
        ),
    ];

    if (rejectedSet.isNotEmpty) {
      _slots = allPossible.where((s) => rejectedSet.contains(s.dbKey)).toList();
    } else {
      _slots = allPossible;
    }
  }

  Future<void> _pickScanAndUpload(
    ({String dbKey, String scannerType, String label}) slot,
  ) async {
    final String? selection = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'Resubmit ${slot.label}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F5E9),
                  child: Icon(Icons.camera_alt, color: Color(0xFF1E855A)),
                ),
                title: const Text('Take Photo'),
                subtitle: const Text('Capture a clear photo of the certificate'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F5E9),
                  child: Icon(Icons.photo_library, color: Color(0xFF1E855A)),
                ),
                title: const Text('Select from Gallery'),
                subtitle: const Text('Choose a clear certificate image'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
            ],
          ),
        ),
      ),
    );

    if (selection == null || !mounted) return;

    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: selection == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (image == null || !mounted) return;

    final Uint8List selectedBytes = await image.readAsBytes();
    File? selectedFile;
    if (!kIsWeb) {
      try {
        selectedFile = File(image.path);
      } catch (_) {}
    }

    if (selectedBytes.length < 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected file is too small. Please provide a clear certificate image.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF1E855A)),
              SizedBox(width: 20),
              Expanded(
                child: Text(
                  'Verifying certificate authenticity...',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final verification = await DocumentVerifier.verifyCertificate(
      imageFile: selectedFile,
      imageBytes: selectedBytes,
      documentType: slot.scannerType,
    );

    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    if (!mounted) return;

    if (!verification.isValid) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 48),
          title: const Text(
            'Document Rejected by Scanner',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Text(
            verification.message,
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Try Again', style: TextStyle(color: Color(0xFF1E855A))),
            ),
          ],
        ),
      );
      return;
    }

    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified, color: Color(0xFF1E855A), size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Legitimate Certificate',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  selectedBytes,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Target: ${slot.label}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: verification.detectedKeywords.take(6).map((k) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF81C784)),
                    ),
                    child: Text(
                      k,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E855A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Upload Document'),
          ),
        ],
      ),
    );

    if (proceed != true || !mounted) return;

    setState(() => _uploadingKeys.add(slot.dbKey));
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('Please sign in first.');
      final filePath =
          '${user.id}/resubmit_${widget.request['id']}_${slot.dbKey}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage.from('request-documents').uploadBinary(
        filePath,
        selectedBytes,
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
      );
      String url;
      try {
        url = await supabase.storage
            .from('request-documents')
            .createSignedUrl(filePath, 60 * 60 * 24 * 30);
      } catch (_) {
        url = supabase.storage.from('request-documents').getPublicUrl(filePath);
      }

      if (mounted) {
        setState(() {
          _uploadedUrls[slot.dbKey] = url;
          _uploadingKeys.remove(slot.dbKey);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingKeys.remove(slot.dbKey));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _submitResubmission() async {
    setState(() => _isSubmitting = true);
    try {
      final reqId = widget.request['id'];
      final rpcRes = await supabase.rpc(
        'customer_resubmit_documents',
        params: {
          'p_request_id': reqId,
          'p_docs': _uploadedUrls,
        },
      );
      if (rpcRes is Map && rpcRes['success'] != true) {
        throw Exception(rpcRes['error'] ?? 'Could not resubmit documents.');
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Resubmission failed: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reason = (widget.request['doc_rejection_reason'] ?? '').toString().trim();
    final allReady = _slots.every((s) => _uploadedUrls.containsKey(s.dbKey));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.upload_file_rounded, color: Color(0xFFD97706), size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Resubmit Rejected Document(s)',
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (reason.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Text(
                  'Reason: $reason',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E), height: 1.35),
                ),
              ),
            ..._slots.map((slot) {
              final isUploaded = _uploadedUrls.containsKey(slot.dbKey);
              final isUploading = _uploadingKeys.contains(slot.dbKey);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isUploaded ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isUploaded ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isUploaded ? Icons.check_circle : Icons.description_outlined,
                      color: isUploaded ? const Color(0xFF1E855A) : const Color(0xFFD97706),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            isUploaded
                                ? 'Verified & ready to submit'
                                : 'Tap Upload to scan & replace',
                            style: TextStyle(
                              fontSize: 11,
                              color: isUploaded ? const Color(0xFF15803D) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: isUploading || _isSubmitting ? null : () => _pickScanAndUpload(slot),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isUploaded ? Colors.white : const Color(0xFF1E855A),
                        foregroundColor: isUploaded ? const Color(0xFF1E855A) : Colors.white,
                        side: isUploaded ? const BorderSide(color: Color(0xFF1E855A)) : null,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      child: isUploading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(isUploaded ? 'Replace' : 'Upload', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: (allReady && !_isSubmitting && _uploadingKeys.isEmpty)
                  ? _submitResubmission
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E855A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      'Submit New Documents',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
