import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cubiclm/controllers/cloud_model_controller.dart';
import 'package:cubiclm/models/cloud_provider_info.dart';
import 'package:cubiclm/controllers/settings_controller.dart';
import 'package:cubiclm/services/cloud/cloud_provider_registry.dart';
import 'package:cubiclm/services/hive_service.dart';
import 'package:cubiclm/services/secure_key_store.dart';

void main() {
  setUp(() {
    Get.testMode = true;
    Get.put(HiveService());
    Get.put(SecureKeyStore());
    Get.put(SettingsController());
  });

  tearDown(() {
    Get.reset();
  });

  CloudModelController makeController() {
    final c = CloudModelController();
    Get.put(c);
    return c;
  }

  CloudProviderInfo info(String id, String name) => CloudProviderInfo(
        id: id,
        name: name,
        description: 'd',
        icon: Icons.cloud_outlined,
      );

  group('provider ordering', () {
    test('custom API is always first', () {
      final c = makeController();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('openrouter', 'OpenRouter'),
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
      ]);
      final ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids.first, 'custom');
    });

    test('keyed providers sort oldest-first in time mode', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
        info('groq', 'Groq'),
        info('mistral', 'Mistral'),
      ]);
      s.openaiKey.value = 'k1';
      s.groqKey.value = 'k2';
      // Only keyed + custom appear; mistral (unkeyed) is excluded.
      var ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom', 'groq', 'openai']);
      // Name mode is pure A–Z among keyed.
      c.providerSortMode.value = 'name';
      ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom', 'groq', 'openai']);
    });

    test('pinned providers outrank everything except custom', () async {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
        info('groq', 'Groq'),
      ]);
      s.openaiKey.value = 'k1';
      s.groqKey.value = 'k2';
      await c.togglePin('openai');
      expect(c.isPinned('openai'), isTrue);
      final ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom', 'openai', 'groq']);
    });

    test('custom cannot be pinned; unkeyed cannot be pinned', () async {
      final c = makeController();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('mistral', 'Mistral'),
      ]);
      await c.togglePin('custom');
      await c.togglePin('mistral');
      expect(c.pinnedProviders, isEmpty);
    });

    test('removing a key unpins it', () async {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([info('groq', 'Groq')]);
      s.groqKey.value = 'k2';
      await c.togglePin('groq');
      expect(c.isPinned('groq'), isTrue);
      s.groqKey.value = '';
      await c.removeApiKey('groq');
      expect(c.isPinned('groq'), isFalse);
    });

    test('background auto-sync never shows UI without an overlay',
        () async {
      // Regression: onInit fires maybeAutoSync fire-and-forget; when the
      // key check lands after a key is set, refreshModels falls back to
      // defaults (no throw) and the success snackbar crashed LATE on the
      // missing overlay ("failed after test completion" flake on CI).
      // Calling it directly with a key set forces that path
      // deterministically: it must settle cleanly either way.
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([info('groq', 'Groq')]);
      s.groqKey.value = 'k2';
      await c.maybeAutoSync();
      // Let the snackbar queue + any stragglers drain: any late crash
      // fails this test right here instead of leaking into the next one.
      await Future.delayed(const Duration(seconds: 2));
      expect(c.isConfigured('groq'), isTrue);
    });

    test('providerOrderIndex follows display order', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('openai', 'OpenAI'),
        info('custom', 'Custom API'),
      ]);
      s.openaiKey.value = 'k1';
      expect(
          c.providerOrderIndex('custom') <
              c.providerOrderIndex('openai'),
          isTrue);
    });

    test('unkeyedProviders returns only providers without keys', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
        info('groq', 'Groq'),
        info('mistral', 'Mistral'),
      ]);
      s.openaiKey.value = 'k1';
      // Only groq and mistral have no key; openai has key, custom excluded.
      final unkeyed = c.unkeyedProviders.map((p) => p.id).toList();
      expect(unkeyed, containsAll(['groq', 'mistral']));
      expect(unkeyed, isNot(contains('openai')));
      expect(unkeyed, isNot(contains('custom')));
    });

    test('no ghost keys: stability mirrors nothing without its own key', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
        info('stability', 'Stability AI'),
      ]);
      // Only the OpenAI key is set — stability must stay unconfigured.
      s.openaiKey.value = 'k-openai';
      expect(c.apiKeyFor('stability'), isEmpty);
      expect(c.isConfigured('stability'), isFalse);
      expect(c.isConfigured('openai'), isTrue);
      final ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom', 'openai']);
      expect(c.unkeyedProviders.map((p) => p.id), contains('stability'));
      // With its own key, stability joins the keyed list.
      s.stabilityKey.value = 'k-stability';
      expect(c.isConfigured('stability'), isTrue);
      expect(
          c.orderedProviders().map((p) => p.id),
          containsAll(['custom', 'openai', 'stability']));
    });

    test('legacy dynamic ids appear in no bucket at all', () async {
      final c = makeController();
      final s = Get.find<SettingsController>();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openrouter', 'OpenRouter'),
        info('groq', 'Groq'),
        // Simulates a leftover pre-purge entry: must be invisible
        // everywhere (no key borrowing, no bucket, no pin).
        info('xiaomi', 'Xiaomi'),
      ]);
      s.openRouterKey.value = 'k-or';
      s.groqKey.value = 'k-groq';
      expect(c.apiKeyFor('xiaomi'), isEmpty);
      expect(c.isConfigured('xiaomi'), isFalse);
      final ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom', 'groq', 'openrouter']);
      expect(c.unkeyedProviders.map((p) => p.id), isNot(contains('xiaomi')));
      await c.togglePin('xiaomi');
      expect(c.pinnedProviders, isEmpty);
    });

    test('unknown provider ids fail closed (no borrowed key)', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      s.openaiKey.value = 'k-openai';
      expect(c.apiKeyFor('no-such-provider'), isEmpty);
      expect(c.isConfigured('no-such-provider'), isFalse);
    });

    test('verifyApiKey rejects non-AIza google keys without network', () async {
      final c = makeController();
      final err = await c.verifyApiKey('google', 'AQ.Ab8xyz');
      expect(err, contains('AIza'));
    });

    test('verifyApiKey rejects empty without touching saved keys', () async {
      final c = makeController();
      final s = Get.find<SettingsController>();
      final err = await c.verifyApiKey('openai', '   ');
      expect(err, isNotNull);
      expect(s.openaiKey.value, isEmpty);
    });

    test('new gateways registered with correct endpoints', () {
      final agent = CloudProviderRegistry.getById('agentrouter')!;
      final orca = CloudProviderRegistry.getById('orcarouter')!;
      final apinex = CloudProviderRegistry.getById('apinex')!;
      expect(agent.endpoint, contains('agentrouter.org/v1'));
      expect(orca.endpoint, contains('api.orcarouter.ai/v1'));
      expect(apinex.endpoint, contains('apinex.bond/v1'));
      for (final p in [agent, orca, apinex]) {
        expect(p.supportsStreaming, isTrue);
        expect(
            p.getModelListCandidates('k').first, contains('/v1/models'));
      }
    });

    test('new gateways start unkeyed with isolated keys', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      for (final id in ['agentrouter', 'orcarouter', 'apinex']) {
        expect(c.apiKeyFor(id), isEmpty);
        expect(c.isConfigured(id), isFalse);
      }
      // Setting one gateway key touches no other provider.
      s.orcarouterKey.value = 'sk-orca-test';
      expect(c.isConfigured('orcarouter'), isTrue);
      expect(c.isConfigured('agentrouter'), isFalse);
      expect(c.isConfigured('apinex'), isFalse);
      expect(c.isConfigured('openrouter'), isFalse);
    });

    test('Opper registered with its compat endpoints', () {
      final opper = CloudProviderRegistry.getById('opper')!;
      expect(opper.name, 'Opper');
      expect(opper.endpoint, 'https://api.opper.ai/v3/compat/chat/completions');
      expect(opper.supportsStreaming, isTrue);
      expect(opper.getModelListCandidates('k').first,
          'https://api.opper.ai/v3/compat/models');
    });

    test('Opper starts unkeyed with an isolated key and default model', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      expect(c.apiKeyFor('opper'), isEmpty);
      expect(c.isConfigured('opper'), isFalse);
      expect(c.activeModelFor('opper'), 'claude-sonnet-4-6');
      // Setting the Opper key touches no other provider.
      s.opperKey.value = 'opper-test-key';
      expect(c.apiKeyFor('opper'), 'opper-test-key');
      expect(c.isConfigured('opper'), isTrue);
      expect(c.isConfigured('openrouter'), isFalse);
      expect(c.isConfigured('apinex'), isFalse);
    });

    test('Hopscotch registered with its endpoints', () {
      final hopscotch = CloudProviderRegistry.getById('hopscotch')!;
      expect(hopscotch.name, 'Hopscotch');
      expect(hopscotch.endpoint,
          'https://api.hopscotchlabs.ai/v1/chat/completions');
      expect(hopscotch.supportsStreaming, isTrue);
      expect(hopscotch.getModelListCandidates('k').first,
          'https://api.hopscotchlabs.ai/v1/models');
    });

    test('Hopscotch starts unkeyed with an isolated key and default model', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      expect(c.apiKeyFor('hopscotch'), isEmpty);
      expect(c.isConfigured('hopscotch'), isFalse);
      expect(c.activeModelFor('hopscotch'), 'z-ai/glm-5.3');
      // Setting the Hopscotch key touches no other provider.
      s.hopscotchKey.value = 'hopscotch-test-key';
      expect(c.apiKeyFor('hopscotch'), 'hopscotch-test-key');
      expect(c.isConfigured('hopscotch'), isTrue);
      expect(c.isConfigured('openrouter'), isFalse);
      expect(c.isConfigured('opper'), isFalse);
    });

    test('TrustedRouter registered with its endpoints', () {
      final trustedrouter = CloudProviderRegistry.getById('trustedrouter')!;
      expect(trustedrouter.name, 'TrustedRouter');
      expect(trustedrouter.endpoint,
          'https://api.trustedrouter.com/v1/chat/completions');
      expect(trustedrouter.supportsStreaming, isTrue);
      expect(trustedrouter.getModelListCandidates('k').first,
          'https://api.trustedrouter.com/v1/models');
      expect(trustedrouter.buildAuthHeaders('k'), {
        'Authorization': 'Bearer k',
        'HTTP-Referer': 'https://cubiclm.app',
        'X-Title': 'CubicLM',
      });
    });

    test('TrustedRouter starts unkeyed with its own key and default model', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      expect(c.apiKeyFor('trustedrouter'), isEmpty);
      expect(c.isConfigured('trustedrouter'), isFalse);
      expect(c.activeModelFor('trustedrouter'), 'deepseek/deepseek-v4-flash');
      // Setting the TrustedRouter key touches no other provider.
      s.trustedrouterKey.value = 'trustedrouter-test-key';
      expect(c.apiKeyFor('trustedrouter'), 'trustedrouter-test-key');
      expect(c.isConfigured('trustedrouter'), isTrue);
      expect(c.isConfigured('openrouter'), isFalse);
      expect(c.isConfigured('opper'), isFalse);
    });

    test('MartLLM registered with its endpoints', () {
      final martllm = CloudProviderRegistry.getById('martllm')!;
      expect(martllm.name, 'MartLLM');
      expect(martllm.endpoint, 'https://api.martllm.com/v1/chat/completions');
      expect(martllm.supportsStreaming, isTrue);
      expect(martllm.getModelListCandidates('k').first,
          'https://api.martllm.com/v1/models');
      expect(martllm.buildAuthHeaders('k'), {'Authorization': 'Bearer k'});
    });

    test('MartLLM starts unkeyed with its own key and default model', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      expect(c.apiKeyFor('martllm'), isEmpty);
      expect(c.isConfigured('martllm'), isFalse);
      expect(c.activeModelFor('martllm'), 'deepseek/deepseek-v4-flash');
      // Setting the MartLLM key touches no other provider.
      s.martllmKey.value = 'martllm-test-key';
      expect(c.apiKeyFor('martllm'), 'martllm-test-key');
      expect(c.isConfigured('martllm'), isTrue);
      expect(c.isConfigured('openrouter'), isFalse);
      expect(c.isConfigured('trustedrouter'), isFalse);
    });

    test('AI API registered with its endpoints', () {
      final aiapi = CloudProviderRegistry.getById('aiapi-network')!;
      expect(aiapi.name, 'AI API (aiapi.network)');
      expect(aiapi.endpoint, 'https://api.aiapi.network/v1/chat/completions');
      expect(aiapi.supportsStreaming, isTrue);
      expect(aiapi.getModelListCandidates('k').first,
          'https://api.aiapi.network/v1/models');
      expect(aiapi.buildAuthHeaders('k'), {'Authorization': 'Bearer k'});
    });

    test('AI API starts unkeyed with its own key and default model', () {
      final c = makeController();
      final s = Get.find<SettingsController>();
      expect(c.apiKeyFor('aiapi-network'), isEmpty);
      expect(c.isConfigured('aiapi-network'), isFalse);
      expect(c.activeModelFor('aiapi-network'), 'deepseek-v4.1-flash');
      // Setting the AI API key touches no other provider.
      s.aiapiNetworkKey.value = 'aiapi-test-key';
      expect(c.apiKeyFor('aiapi-network'), 'aiapi-test-key');
      expect(c.isConfigured('aiapi-network'), isTrue);
      expect(c.isConfigured('openrouter'), isFalse);
      expect(c.isConfigured('martllm'), isFalse);
    });

    test('AI API flash models are not tagged FREE', () async {
      final c = makeController();
      final s = Get.find<SettingsController>();
      s.aiapiNetworkKey.value = 'aiapi-test-key';
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://api.aiapi.network/v1/models');
        expect(request.headers['Authorization'], 'Bearer aiapi-test-key');
        return http.Response(
            '{"data":[{"id":"deepseek-v4.1-flash","owned_by":"DeepSeek",'
            '"type":"text","context_length":1000000}]}',
            200);
      });
      await http.runWithClient(
          () => c.refreshModels('aiapi-network'), () => client);
      expect(c.modelsByProvider['aiapi-network'], ['deepseek-v4.1-flash']);
      expect(c.modelTagsByProvider['aiapi-network']!['deepseek-v4.1-flash'],
          ['1000K', 'DeepSeek']);
    });

    test('orderedProviders excludes unkeyed providers', () {
      final c = makeController();
      c.allProviders.clear();
      c.allProviders.assignAll([
        info('custom', 'Custom API'),
        info('openai', 'OpenAI'),
        info('mistral', 'Mistral'),
      ]);
      // No keys set → only custom appears.
      final ids = c.orderedProviders().map((p) => p.id).toList();
      expect(ids, ['custom']);
    });
  });
}
