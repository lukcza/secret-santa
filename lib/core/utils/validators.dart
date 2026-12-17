class Validators {
  static final RegExp emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');

  static final RegExp _plainDecimalRegex = RegExp(r'^-?(\d+\.?\d*|\.\d+)$');

  static String? validateEmail(
    String? value, {
    String? emptyMessage,
    String? invalidMessage,
  }) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage ?? 'Email is required';
    }
    if (!emailRegex.hasMatch(value.trim())) {
      return invalidMessage ?? 'Please enter a valid email';
    }
    return null;
  }

  static String? validatePassword(
    String? value, {
    String? emptyMessage,
    String? tooShortMessage,
    int minLength = 6,
  }) {
    if (value == null || value.isEmpty) {
      return emptyMessage ?? 'Password is required';
    }
    if (value.length < minLength) {
      return tooShortMessage ??
          'Password must be at least $minLength characters';
    }
    return null;
  }

  static String? validateConfirmPassword(
    String? value,
    String? originalPassword, {
    String? emptyMessage,
    String? mismatchMessage,
  }) {
    if (value == null || value.isEmpty) {
      return emptyMessage ?? 'Please confirm your password';
    }
    if (value != originalPassword) {
      return mismatchMessage ?? 'Passwords do not match';
    }
    return null;
  }

  static String? validateName(
    String? value, {
    String? emptyMessage,
    String? tooShortMessage,
    int minLength = 2,
  }) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage ?? 'Name is required';
    }
    if (value.trim().length < minLength) {
      return tooShortMessage ?? 'Name must be at least $minLength characters';
    }
    return null;
  }

  static String? validateBudget(
    String? value, {
    double min = 1,
    double max = 10000,
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Budget is required';
    }
    final normalized = value.trim().replaceAll(',', '.');
    if (!_plainDecimalRegex.hasMatch(normalized)) {
      return 'Enter a valid number';
    }
    final number = double.tryParse(normalized);
    if (number == null || !number.isFinite) {
      return 'Enter a valid number';
    }
    if (number < min) {
      return 'Budget must be at least $min';
    }
    if (number > max) {
      return 'Budget must be at most $max';
    }
    return null;
  }

  static String? validateRequired(String? value, {String? message}) {
    if (value == null || value.trim().isEmpty) {
      return message ?? 'This field is required';
    }
    return null;
  }
}
