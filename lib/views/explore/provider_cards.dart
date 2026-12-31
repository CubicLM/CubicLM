import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/cloud_model_controller.dart';
import '../../models/cloud_provider_info.dart';
import '../../controllers/model_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../models/ai_model.dart';
import '../../services/cloud/model_health.dart';
import '../../services/inference_service.dart';
import '../../theme/design_tokens.dart';
import 'provider_dialogs.dart';
import 'provider_theme.dart';
import 'package:google_fonts/google_fonts.dart';

part 'provider_cards_main.dart';
part 'provider_cards_chips.dart';
part 'provider_cards_tile.dart';

const Map<String, String> providerKeyUrls = {
  'openrouter': 'https://openrouter.ai/keys',
  'openai': 'https://platform.openai.com/api-keys',
  'anthropic': 'https://console.anthropic.com/settings/keys',
  'google': 'https://aistudio.google.com/app/apikey',
  'deepseek': 'https://platform.deepseek.com/api_keys',
  'groq': 'https://console.groq.com/keys',
  'nvidia': 'https://build.nvidia.com/',
  'cerebras': 'https://cloud.cerebras.ai/platform/',
  'cohere': 'https://dashboard.cohere.com/api-keys',
  'fireworks': 'https://fireworks.ai/account/api-keys',
  'huggingface': 'https://huggingface.co/settings/tokens',
  'kimi': 'https://platform.moonshot.cn/console/api-keys',
  'mistral': 'https://console.mistral.ai/api-keys/',
  'perplexity': 'https://www.perplexity.ai/settings/api',
  'stability': 'https://platform.stability.ai/account/keys',
  'together': 'https://api.together.ai/settings/api-keys',
  'xai': 'https://console.x.ai/',
  'zai': 'https://open.bigmodel.cn/usercenter/apikeys',
  'opper': 'https://platform.opper.ai/',
  'hopscotch': 'https://platform.hopscotchlabs.ai/keys',
  'trustedrouter':
      'https://trustedrouter.com/console/api-keys?utm_source=cubiclm',
  'martllm':
      'https://martllm.com/signup?ref=agent:cubiclm&next=/dashboard/keys',
  'aiapi-network': 'https://aiapi.network/keys',
  'orcarouter': 'https://orcarouter.com/',
  'tokenrouter': 'https://tokenrouter.io/',
  'agentrouter': 'https://agentrouter.org/',
  'apinex': 'https://apinex.ai/',
  'xkiro': 'https://xkiro.ai/',
};

