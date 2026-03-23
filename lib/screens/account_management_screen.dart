import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// Parehong impormasyon tulad sa registration: pangalan, email, phone; password at delete.
class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  State<AccountManagementScreen> createState() => _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  final AuthService _authService = AuthService();

  Future<void> _showEditTextDialog({
    required String title,
    required String label,
    required String currentValue,
    required TextInputType keyboardType,
    required Future<bool> Function(String newValue) onSave,
  }) async {
    final controller = TextEditingController(text: currentValue);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit $title', style: const TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          keyboardType: keyboardType,
          autofocus: true,
          decoration: InputDecoration(
            labelText: label,
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF527DA3)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('SAVE', style: TextStyle(color: Color(0xFF527DA3), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (result != true || !mounted) return;
    final ok = await onSave(controller.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? '$title updated.' : 'Could not update $title.'),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );
  }

  Future<bool> _saveFullName(String name, Map<String, dynamic>? profile) {
    return _authService.updateUserProfile(
      name: name,
      username: (profile?['username'] as String?) ?? '',
      bio: (profile?['bio'] as String?) ?? '',
      phoneNumber: (profile?['phoneNumber'] as String?) ?? '',
      profileColor: profile?['profileColor'] as int?,
    );
  }

  Future<bool> _savePhone(String phone, Map<String, dynamic>? profile) {
    return _authService.updateUserProfile(
      name: (profile?['name'] as String?) ?? '',
      username: (profile?['username'] as String?) ?? '',
      bio: (profile?['bio'] as String?) ?? '',
      phoneNumber: phone,
      profileColor: profile?['profileColor'] as int?,
    );
  }

  void _showChangePasswordDialog() {
    final current = TextEditingController();
    final newPass = TextEditingController();
    final confirm = TextEditingController();
    var obscure1 = true;
    var obscure2 = true;
    var obscure3 = true;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: current,
                    obscureText: obscure1,
                    decoration: InputDecoration(
                      labelText: 'Current password',
                      floatingLabelStyle: const TextStyle(color: Color(0xFF527DA3)),
                      suffixIcon: IconButton(
                        icon: Icon(obscure1 ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscure1 = !obscure1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: newPass,
                    obscureText: obscure2,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      floatingLabelStyle: const TextStyle(color: Color(0xFF527DA3)),
                      suffixIcon: IconButton(
                        icon: Icon(obscure2 ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscure2 = !obscure2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirm,
                    obscureText: obscure3,
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      floatingLabelStyle: const TextStyle(color: Color(0xFF527DA3)),
                      suffixIcon: IconButton(
                        icon: Icon(obscure3 ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscure3 = !obscure3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
              ),
              TextButton(
                onPressed: () async {
                  if (newPass.text != confirm.text) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('New passwords do not match')),
                    );
                    return;
                  }
                  if (newPass.text.length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Password must be at least 6 characters')),
                    );
                    return;
                  }
                  final user = FirebaseAuth.instance.currentUser;
                  final email = user?.email;
                  if (user == null || email == null) return;
                  try {
                    final cred = EmailAuthProvider.credential(
                      email: email,
                      password: current.text,
                    );
                    await user.reauthenticateWithCredential(cred);
                    await user.updatePassword(newPass.text);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Password updated.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  } on FirebaseAuthException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.message ?? 'Password change failed')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('$e')),
                      );
                    }
                  }
                },
                child: const Text('UPDATE', style: TextStyle(color: Color(0xFF527DA3), fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Color(0xFF527DA3)),
        title: const Text(
          'Account Management',
          style: TextStyle(
            color: Color(0xFF527DA3),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _authService.userProfileStream(),
        builder: (context, snapshot) {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Sign in to manage your account.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF527DA3)));
          }

          final profile = snapshot.data;
          final nameFromProfile = (profile?['name'] as String?)?.trim();
          final name = (nameFromProfile != null && nameFromProfile.isNotEmpty)
              ? nameFromProfile
              : (user.displayName ?? '');
          final phone = (profile?['phoneNumber'] as String?)?.trim() ?? '';
          final email = user.email ?? (profile?['email'] as String?) ?? '';

          return ListView(
            children: [
              _buildSectionHeader('Your details'),
              _buildListTile(
                Icons.person_outline,
                'Full Name',
                () => _showEditTextDialog(
                  title: 'Full Name',
                  label: 'Full Name',
                  currentValue: name,
                  keyboardType: TextInputType.name,
                  onSave: (v) => _saveFullName(v, profile),
                ),
                subtitle: name.isEmpty ? '—' : name,
              ),
              _buildListTile(
                Icons.email_outlined,
                'Email Address',
                null,
                subtitle: email.isEmpty ? '—' : email,
                readOnly: true,
              ),
              _buildListTile(
                Icons.phone_outlined,
                'Phone Number',
                () => _showEditTextDialog(
                  title: 'Phone Number',
                  label: 'Phone Number',
                  currentValue: phone,
                  keyboardType: TextInputType.phone,
                  onSave: (v) => _savePhone(v, profile),
                ),
                subtitle: phone.isEmpty ? 'No phone number' : phone,
              ),
              const Divider(height: 32),
              _buildSectionHeader('Security'),
              _buildListTile(
                Icons.lock_outline,
                'Change Password',
                _showChangePasswordDialog,
              ),
              const Divider(height: 32),
              _buildSectionHeader('Privacy & Data'),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                ),
                title: const Text(
                  'Delete your data and account',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text('Permanent action. Cannot be undone.'),
                onTap: () => _showDeleteConfirmation(context),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildListTile(
    IconData icon,
    String title,
    VoidCallback? onTap, {
    String? subtitle,
    bool readOnly = false,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF527DA3).withAlpha(25),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: const Color(0xFF527DA3), size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: readOnly ? null : const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
      onTap: readOnly ? null : onTap,
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Account?', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'This action is permanent and cannot be undone. All your messages, photos, and personal data will be erased forever.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
            },
            child: const Text('DELETE', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
