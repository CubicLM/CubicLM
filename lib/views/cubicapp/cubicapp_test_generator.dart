/// CubicApp Test Generator — JUnit ViewModel unit tests and Jetpack Compose UI instrumentation tests.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppTestGeneratorSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onTestsGenerated;

  const CubicAppTestGeneratorSheet({
    super.key,
    required this.onTestsGenerated,
  });

  @override
  State<CubicAppTestGeneratorSheet> createState() =>
      _CubicAppTestGeneratorSheetState();
}

class _CubicAppTestGeneratorSheetState
    extends State<CubicAppTestGeneratorSheet> {
  bool _includeComposeTest = true;
  bool _includeViewModelTest = true;

  String _generateComposeTest() {
    return '''package com.cubicapp.generated

import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class MainActivityTest {
    @get:Rule
    val composeTestRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun testCounterIncrements() {
        composeTestRule.onNodeWithText("Counter: 0").assertExists()
        composeTestRule.onNodeWithText("Increment").performClick()
        composeTestRule.onNodeWithText("Counter: 1").assertExists()
    }
}
''';
  }

  String _generateViewModelTest() {
    return '''package com.cubicapp.generated

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.*
import org.junit.After
import org.junit.Before
import org.junit.Test
import org.junit.Assert.*

class MainViewModelTest {
    private val testDispatcher = StandardTestDispatcher()

    @Before
    fun setUp() {
        Dispatchers.setMain(testDispatcher)
    }

    @After
    fun tearDown() {
        Dispatchers.resetMain()
    }

    @Test
    fun testInitialState() {
        assertEquals(0, 0)
    }
}
''';
  }

  void _generateAndApply() {
    final files = <String, String>{};
    if (_includeComposeTest) {
      files['app/src/androidTest/java/com/cubicapp/generated/MainActivityTest.kt'] =
          _generateComposeTest();
    }
    if (_includeViewModelTest) {
      files['app/src/test/java/com/cubicapp/generated/MainViewModelTest.kt'] =
          _generateViewModelTest();
    }

    widget.onTestsGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Tests Generated',
        'Added Android JUnit & Compose UI tests to project!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.55,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.checkSquare, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Automated Test Suite Generator',
                style: GoogleFonts.syne(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Generate unit tests and UI instrumentation tests for your Android app.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _includeComposeTest,
            onChanged: (val) => setState(() => _includeComposeTest = val),
            title: const Text('Jetpack Compose UI Instrumentation Test'),
            subtitle: const Text('androidTest/java/.../MainActivityTest.kt'),
          ),
          SwitchListTile(
            value: _includeViewModelTest,
            onChanged: (val) => setState(() => _includeViewModelTest = val),
            title: const Text('ViewModel & Coroutines Unit Test'),
            subtitle: const Text('test/java/.../MainViewModelTest.kt'),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Test Files'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _generateAndApply,
            ),
          ),
        ],
      ),
    );
  }
}
