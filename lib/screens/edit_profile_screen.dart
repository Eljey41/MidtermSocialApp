import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final AuthService _authService = AuthService();

  bool _isDarkMode = false;
  bool _loading = true;
  bool _saving = false;

  Color _selectedProfileColor = const Color(0xFF527DA3);

  final List<Color> _availableColors = [
    const Color(0xFF527DA3),
    Colors.red,
    Colors.pink,
    Colors.purple,
    Colors.deepPurple,
    Colors.indigo,
    Colors.blue,
    Colors.lightBlue,
    Colors.cyan,
    Colors.teal,
    Colors.green,
    Colors.lightGreen,
    Colors.lime,
    Colors.yellow,
    Colors.amber,
    Colors.orange,
    Colors.deepOrange,
    Colors.brown,
    Colors.grey,
    Colors.blueGrey,
  ];

  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _authService.currentUser;
    final data = await _authService.getUserProfileOnce();

    if (!mounted) return;

    if (user == null) {
      setState(() => _loading = false);
      return;
    }

    final fullName = (data?['name'] as String?)?.trim() ?? '';
    if (fullName.isEmpty) {
      final local = user.email?.split('@').first ?? '';
      _firstNameController.text = local;
      _lastNameController.text = '';
    } else {
      final parts = fullName.split(RegExp(r'\s+'));
      _firstNameController.text = parts.isNotEmpty ? parts.first : '';
      _lastNameController.text = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    }

    var rawUser = (data?['username'] as String?)?.trim() ?? '';
    if (rawUser.startsWith('@')) rawUser = rawUser.substring(1);
    _usernameController.text = rawUser;

    _phoneController.text = (data?['phoneNumber'] as String?)?.trim() ?? '';
    _bioController.text = (data?['bio'] as String?)?.trim() ?? '';

    final colorVal = data?['profileColor'] as int?;
    if (colorVal != null) {
      _selectedProfileColor = Color(colorVal);
    }

    setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_saving) return;

    final user = _authService.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not signed in')),
        );
      }
      return;
    }

    setState(() => _saving = true);

    final first = _firstNameController.text.trim();
    final last = _lastNameController.text.trim();
    final fullName = '$first $last'.trim();
    final resolvedName = fullName.isEmpty
        ? (user.email?.split('@').first ?? 'User')
        : fullName;

    final ok = await _authService.updateUserProfile(
      name: resolvedName,
      username: _usernameController.text.trim(),
      bio: _bioController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      profileColor: _selectedProfileColor.toARGB32(),
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile saved'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save profile')),
      );
    }
  }

  void _showColorPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose Profile Color',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF527DA3),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 250,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: _availableColors.length,
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedProfileColor = _availableColors[index];
                        });
                        Navigator.pop(context);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selectedProfileColor == _availableColors[index]
                                ? Colors.black
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          backgroundColor: _availableColors[index],
                          child: const Icon(Icons.person, color: Colors.white, size: 24),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF527DA3)),
        ),
      );
    }

    if (_authService.currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFF527DA3)),
        ),
        body: const Center(
          child: Text('Sign in to edit your profile.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF527DA3)),
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            color: Color(0xFF527DA3),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF527DA3)),
                  )
                : const Text(
                    'Done',
                    style: TextStyle(
                      color: Color(0xFF527DA3),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Center(
            child: GestureDetector(
              onTap: _showColorPicker,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: _selectedProfileColor,
                    child: const Icon(Icons.person, size: 70, color: Colors.white),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 4,
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white,
                      child: const Icon(Icons.palette, size: 20, color: Color(0xFF527DA3)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          _buildTextField(_firstNameController, 'Name', Icons.person_outline),
          const SizedBox(height: 16),
          _buildTextField(_lastNameController, 'Last Name', Icons.person_outline),
          const SizedBox(height: 16),
          _buildTextField(_phoneController, 'Phone', Icons.phone_outlined,
              keyboardType: TextInputType.phone),
          const SizedBox(height: 16),
          _buildTextField(_usernameController, 'Username', Icons.alternate_email),
          const SizedBox(height: 16),
          _buildTextField(_bioController, 'Bio', Icons.info_outline, maxLines: 4),
          const SizedBox(height: 32),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              'Appearance',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF527DA3),
              ),
            ),
          ),
          SwitchListTile(
            secondary: Icon(
              _isDarkMode ? Icons.dark_mode : Icons.light_mode,
              color: const Color(0xFF527DA3),
            ),
            title: const Text('Dark Mode'),
            value: _isDarkMode,
            activeThumbColor: const Color(0xFF527DA3),
            onChanged: (bool value) {
              setState(() {
                _isDarkMode = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF527DA3)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF527DA3), width: 2),
        ),
      ),
    );
  }
}
