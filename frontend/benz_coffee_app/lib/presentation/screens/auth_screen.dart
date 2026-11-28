
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../data/repositories/mock_repository.dart';
import '../../data/api/settings_api.dart';
import '../shell/app_shell.dart';

enum _AuthMode {
  login,
  recovery,
  reset,
  confirm,
  success,
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final FocusNode _keyboardFocus = FocusNode();
  final TextEditingController _recoveryController =
      TextEditingController();

  _AuthMode _mode = _AuthMode.login;

  String _pin = '';
  String _newPin = '';
  String _verifiedRecoveryCode = ' '; //holds verified code until reset passcode submits
  String _error = '';

  bool _locked = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _requestKeyboardFocus();
  }

  @override
  void dispose() {
    _keyboardFocus.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  void _requestKeyboardFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (_mode != _AuthMode.recovery &&
          _mode != _AuthMode.success) {
        _keyboardFocus.requestFocus();
      }
    });
  }

  void _changeMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _pin = '';
      _error = '';
    });

    _requestKeyboardFocus();
  }

  void _enterDigit(String digit) {
    if (_locked || _isSubmitting || _pin.length >= 4) return;

    setState(() {
      _pin += digit;
      _error = '';
    });

    if (_pin.length == 4) {
      _submitPin();
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;

    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _clearPin() {
    setState(() {
      _pin = '';
      _error = '';
    });
  }

  KeyEventResult _handleKeyboard(
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (_mode == _AuthMode.recovery ||
        _mode == _AuthMode.success) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.escape) {
      _clearPin();
      return KeyEventResult.handled;
    }

    final character = event.character;

    if (character != null &&
        RegExp(r'^[0-9]$').hasMatch(character)) {
      _enterDigit(character);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  Future<void> _submitPin() async {
    if (_isSubmitting) return;

    if (_mode == _AuthMode.login) {
      final enteredPin = _pin;
      setState(() => _isSubmitting = true);

      try {
        await SettingsApi.verifyPasscode(enteredPin);
        if (!mounted) return;
        MockDataHub.instance.reloadAll();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AppShell()),
        );
      } on AuthApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _pin = '';
          _locked = e.locked;
          _error = e.locked
              ? e.message
              : (e.attemptsRemaining != null
                  ? '${e.message} (${e.attemptsRemaining} attempts left)'
                  : e.message);
        });
        _requestKeyboardFocus();
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _pin = '';
          _error = 'Cannot reach server. Check your connection.';
        });
        _requestKeyboardFocus();
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
      return;
    }

    if (_mode == _AuthMode.reset) {
      _newPin = _pin;
      _changeMode(_AuthMode.confirm);
      return;
    }

    if (_mode == _AuthMode.confirm) {
      if (_pin != _newPin) {
        setState(() {
          _pin = '';
          _error = 'PINs do not match. Try again.';
        });
        _requestKeyboardFocus();
        return;
      }

      setState(() => _isSubmitting = true);
      try {
        await SettingsApi.resetPasscode(
          recoveryCode: _verifiedRecoveryCode,
          newPasscode: _newPin,
          confirmPasscode: _pin,
        );
        if (!mounted) return;

        // Keep local MockDataHub in sync if anything else still reads it
        MockDataHub.instance.getSettings().passcode = _pin;

        setState(() {
          _pin = '';
          _newPin = '';
          _verifiedRecoveryCode = '';
          _locked = false;
          _error = '';
          _mode = _AuthMode.success;
        });
      } on AuthApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _pin = '';
          _locked = e.locked;
          _error = e.message;
        });
        _requestKeyboardFocus();
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _pin = '';
          _error = 'Cannot reach server. Check your connection.';
        });
        _requestKeyboardFocus();
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
    }
  }


  Future<void> _verifyRecovery() async {
    if (_isSubmitting) return;
    final code = _recoveryController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Please enter your recovery code.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = '';
    });

    try {
      await SettingsApi.verifyRecoveryCode(code);
      if (!mounted) return;
      _verifiedRecoveryCode = code.toUpperCase();
      _recoveryController.clear();
      _locked = false;
      _changeMode(_AuthMode.reset);
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _locked = e.locked;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Cannot reach server. Check your connection.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String get _title {
    switch (_mode) {
      case _AuthMode.login:
        return 'Welcome to BENZ Coffee';
      case _AuthMode.recovery:
        return 'Recover your passcode';
      case _AuthMode.reset:
        return 'Create a new PIN';
      case _AuthMode.confirm:
        return 'Confirm your PIN';
      case _AuthMode.success:
        return 'PIN updated successfully';
    }
  }

  Widget _buildPinIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        final filled = index < _pin.length;

        return Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.symmetric(
            horizontal: 8,
          ),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled
                ? BenzColors.primaryBrown
                : Colors.white,
            border: Border.all(
              color: BenzColors.primaryBrown,
              width: 2,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildKeypadButton(String key) {
    return OutlinedButton(
      onPressed: _locked
          ? null
          : () {
              if (key == 'clear') {
                _clearPin();
              } else if (key == 'back') {
                _backspace();
              } else {
                _enterDigit(key);
              }

              _requestKeyboardFocus();
            },
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 4,
        ),
        side: const BorderSide(
          color: BenzColors.primaryBrown,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: key == 'back'
          ? const Icon(
              Icons.backspace_outlined,
              size: 20,
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                key == 'clear' ? 'Clear' : key,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: key == 'clear' ? 13 : 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
    );
  }

  Widget _buildKeypad() {
    const keys = [
      '1', '2', '3',
      '4', '5', '6',
      '7', '8', '9',
      'clear', '0', 'back',
    ];

    return SizedBox(
      width: 260,
      child: GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.45,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: keys.map(_buildKeypadButton).toList(),
      ),
    );
  }

  Widget _buildRecoveryScreen() {
    return Column(
      children: [
        TextField(
          controller: _recoveryController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Recovery code',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _verifyRecovery(),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _isSubmitting ? null : _verifyRecovery,
            child: Text(_isSubmitting ? 'Verifying...' : 'Verify recovery code'),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessScreen() {
    return Column(
      children: [
        const Icon(
          Icons.check_circle,
          size: 64,
          color: Colors.green,
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () {
              _changeMode(_AuthMode.login);
            },
            child: const Text('Return to login'),
          ),
        ),
      ],
    );
  }

  Widget _buildPinScreen() {
    return Column(
      children: [
        _buildPinIndicators(),
        const SizedBox(height: 24),
        _buildKeypad(),
      ],
    );
  }

  Widget _buildContent() {
    if (_mode == _AuthMode.recovery) {
      return _buildRecoveryScreen();
    }

    if (_mode == _AuthMode.success) {
      return _buildSuccessScreen();
    }

    return _buildPinScreen();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BenzColors.surfaceCream,
      body: Focus(
        focusNode: _keyboardFocus,
        autofocus: true,
        onKeyEvent: _handleKeyboard,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: Card(
                color: Colors.white,
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/benz_logo_brown.png',
                        width: 110,
                        height: 110,
                        fit: BoxFit.contain,
                      ),

                      const SizedBox(height: 16),

                      Text(
                        _title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: BenzColors.darkEspresso,
                        ),
                      ),

                      const SizedBox(height: 10),

                      if (_mode != _AuthMode.success)
                        Text(
                          _mode == _AuthMode.recovery
                              ? 'Enter your recovery code to continue.'
                              : 'Enter your 4-digit PIN.',
                          textAlign: TextAlign.center,
                        ),

                      const SizedBox(height: 24),

                      _buildContent(),

                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          _error,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      if (_mode == _AuthMode.login)
                        TextButton(
                          onPressed: () {
                            _changeMode(_AuthMode.recovery);
                          },
                          child: const Text(
                            'Forgot passcode?',
                          ),
                        ),

                      if (_mode != _AuthMode.login &&
                          _mode != _AuthMode.success)
                        TextButton(
                          onPressed: () {
                            _changeMode(_AuthMode.login);
                          },
                          child: const Text(
                            'Back to login',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
