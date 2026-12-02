import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/item.dart';
import '../../services/claim_service.dart';
import '../../services/supabase_client.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

/// Submit Claim Request Screen backed by Supabase ClaimService
class SubmitClaimScreen extends StatefulWidget {
  const SubmitClaimScreen({super.key});

  @override
  State<SubmitClaimScreen> createState() => _SubmitClaimScreenState();
}

class _SubmitClaimScreenState extends State<SubmitClaimScreen> {
  final _justificationController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _claimService = ClaimService();
  final _imagePicker = ImagePicker();

  XFile? _evidencePhoto;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _justificationController.dispose();
    super.dispose();
  }

  Future<void> _pickEvidence() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1280,
      );
      if (picked != null && mounted) {
        setState(() => _evidencePhoto = picked);
      }
    } catch (e) {
      debugPrint('SubmitClaimScreen._pickEvidence error: $e');
    }
  }

  Future<void> _handleSubmit(Item item) async {
    if (_isSubmitting) return;
    if (item.userId == currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot claim your own item.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await _claimService.submitClaim(
        itemId: item.id,
        description: _justificationController.text.trim(),
        evidence: _evidencePhoto,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Column(
            children: [
              Icon(Icons.hourglass_top_rounded,
                  color: AppTheme.statusPending, size: 52),
              SizedBox(height: 12),
              Text(
                'Claim Submitted',
                style: TextStyle(
                  color: AppTheme.textMain,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: const Text(
            'Your claim is waiting for administrator review. You will receive a notification once verified.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            CustomButton(
              text: 'View My Claims',
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushReplacementNamed(context, AppRoutes.myClaims);
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ClaimService.friendlyError(e)),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = ModalRoute.of(context)?.settings.arguments as Item?;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submit Claim')),
        body: const Center(
          child: Text('Invalid item selected.',
              style: TextStyle(color: AppTheme.textMain)),
        ),
      );
    }

    final isOwner = item.userId == currentUid;
    final imgUrl = item.firstImageUrl;

    return Scaffold(
      backgroundColor: AppTheme.lightBackground,
      appBar: AppBar(
        title: const Text('Submit Claim Request'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textMain,
        elevation: 0.5,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Item Summary Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: imgUrl != null
                            ? CachedNetworkImage(
                                imageUrl: imgUrl,
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 64,
                                height: 64,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.image_outlined,
                                    color: AppTheme.textSubtle),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                color: AppTheme.textMain,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Location: ${item.locationName ?? 'Campus'}',
                              style: const TextStyle(
                                color: AppTheme.accentCyan,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (isOwner)
                  const Text(
                    'You cannot claim your own item.',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else ...[
                  const Text(
                    'Why do you believe this item belongs to you?',
                    style: TextStyle(
                      color: AppTheme.textMain,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Describe unique identifiers, markings, contents, or serial numbers that prove ownership.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Proof of Ownership Justification',
                    hint:
                        'e.g. My student ID card is inside the wallet, along with a blue key fob...',
                    controller: _justificationController,
                    maxLines: 5,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please provide ownership justification details';
                      }
                      if (val.trim().length < 10) {
                        return 'Please enter at least 10 characters describing ownership proof';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _pickEvidence,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      _evidencePhoto == null
                          ? 'Attach Evidence Photo (Optional)'
                          : 'Change Evidence Photo',
                    ),
                  ),
                  if (_evidencePhoto != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_evidencePhoto!.path),
                        height: 140,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  CustomButton(
                    text: 'Submit Claim',
                    icon: Icons.send_rounded,
                    isLoading: _isSubmitting,
                    onPressed: _isSubmitting ? null : () => _handleSubmit(item),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
