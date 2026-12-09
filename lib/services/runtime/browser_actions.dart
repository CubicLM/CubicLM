/// Browser Automation actions: plan parsing + safe JavaScript
/// generation for the live preview WebView.
///
/// Pure Dart (no Flutter deps) so the action planner is
/// unit-testable. The controller executes the generated script via
/// `evaluateJavascript` on the preview controller, waits, then
/// re-snapshots — giving the agent real click/type evidence instead
/// of screenshot-only review. No database, no network beyond the
/// already-serving local preview.
library;

import 'dart:convert';

/// One browser action the planner asked for.
class BrowserAction {
  final String kind; // click | type | submit | scroll
  final String target; // CSS selector / text query (click), selector (type)
  final String text; // text to type (type)

  const BrowserAction(this.kind, this.target, [this.text = '']);

  bool get isClick => kind == 'click';
  bool get isType => kind == 'type';
  bool get isSubmit => kind == 'submit';
  bool get isScroll => kind == 'scroll';

  Map<String, dynamic> toMap() =>
      {'kind': kind, 'target': target, 'text': text};
}

/// JSON shape the review model must return when it wants actions:
/// `{"ok":..., "issues":[...], "actions":[{"kind":"click","target":"button.submit"},
/// {"kind":"type","target":"input[name=email]","text":"a@b.c"},
/// {"kind":"submit","target":"form"}, {"kind":"scroll","target":"bottom"}]}`
/// Parsed leniently: unknown kinds dropped, caps enforced.
List<BrowserAction> parseBrowserActions(dynamic decoded, {int max = 4}) {
  if (decoded is! Map) return const [];
  final raw = decoded['actions'];
  if (raw is! List) return const [];
  final out = <BrowserAction>[];
  for (final a in raw) {
    if (out.length >= max) break;
    if (a is! Map) continue;
    final kind = (a['kind'] ?? '').toString().trim().toLowerCase();
    final target = (a['target'] ?? '').toString().trim();
    final text = (a['text'] ?? '').toString();
    if (kind == 'click' && target.isNotEmpty) {
      out.add(BrowserAction('click', target));
    } else if (kind == 'type' && target.isNotEmpty) {
      out.add(BrowserAction('type', target, text));
    } else if (kind == 'submit') {
      out.add(BrowserAction('submit', target.isEmpty ? 'form' : target));
    } else if (kind == 'scroll') {
      out.add(BrowserAction('scroll', target));
    }
  }
  return out;
}

/// Parse a review reply's `actions` array out of free text (the
/// model is asked for JSON only, but vision models often wrap it).
/// Returns [] when nothing parseable is found.
List<BrowserAction> parseBrowserActionsFromRaw(String raw, {int max = 4}) {
  try {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) return const [];
    final decoded = jsonDecode(raw.substring(start, end + 1));
    return parseBrowserActions(decoded, max: max);
  } catch (_) {
    return const [];
  }
}

/// JSON-escape a Dart string for safe embedding in generated JS.
String _jsStr(String s) {
  final buf = StringBuffer('"');
  for (final u in s.codeUnits) {
    switch (u) {
      case 0x22: // "
        buf.write(r'\"');
        break;
      case 0x5C: // backslash
        buf.write(r'\\');
        break;
      case 0x0A:
        buf.write(r'\n');
        break;
      case 0x0D:
        buf.write(r'\r');
        break;
      case 0x09:
        buf.write(r'\t');
        break;
      case 0x2028:
      case 0x2029:
        buf.write('�');
        break;
      default:
        if (u < 0x20) {
          buf.write('\\u${u.toRadixString(16).padLeft(4, '0')}');
        } else {
          buf.writeCharCode(u);
        }
    }
  }
  buf.write('"');
  return buf.toString();
}

/// Reject selectors/text that look like script injection or
/// destructive navigation. Conservative on purpose: the planner
/// runs inside an already-reviewed, locally-served preview.
bool browserActionTargetSafe(String target) {
  final t = target.trim().toLowerCase();
  if (t.isEmpty || t.length > 220) return false;
  if (t.contains('javascript:') || t.contains('data:text') ||
      t.contains('<script') || t.contains('</script')) {
    return false;
  }
  if (t.contains('eval(') || t.contains('innerhtml') ||
      t.contains('document.write')) {
    return false;
  }
  return true;
}

/// Build the JS that performs [action] and returns a JSON summary
/// `{"done":bool,"detail":"..."}`. Generated JS never navigates
/// (no location changes), never evals, and only touches the first
/// matching element.
String buildBrowserActionJs(BrowserAction action) {
  final target = _jsStr(action.target.trim());
  switch (action.kind) {
    case 'click':
      final text = _jsStr(action.target.trim());
      return '''
(function(){try{
var el=document.querySelector($target);
if(!el){var q=$text.toLowerCase();var all=document.querySelectorAll('button,a,[role=button],input[type=submit]');
for(var i=0;i<all.length;i++){var t=(all[i].innerText||all[i].value||all[i].getAttribute('aria-label')||'').toLowerCase();
if(t.indexOf(q)>=0){el=all[i];break;}}}
if(!el)return JSON.stringify({done:false,detail:'not found: '+$target});
el.scrollIntoView({block:'center'});el.focus&&el.focus();el.click();
return JSON.stringify({done:true,detail:'clicked '+(el.tagName||'')+' '+(el.innerText||el.value||'').slice(0,80)});}catch(e){return JSON.stringify({done:false,detail:String(e)});}})()
''';
    case 'type':
      final value = _jsStr(action.text);
      return '''
(function(){try{
var el=document.querySelector($target);
if(!el)return JSON.stringify({done:false,detail:'not found: '+$target});
el.scrollIntoView({block:'center'});el.focus&&el.focus();
var proto=el.tagName==='TEXTAREA'?window.HTMLTextAreaElement&&window.HTMLTextAreaElement.prototype:window.HTMLInputElement&&window.HTMLInputElement.prototype;
var setter=proto&&Object.getOwnPropertyDescriptor(proto,'value');
if(setter&&setter.set)setter.set.call(el,$value);else el.value=$value;
el.dispatchEvent(new Event('input',{bubbles:true}));
el.dispatchEvent(new Event('change',{bubbles:true}));
return JSON.stringify({done:true,detail:'typed into '+(el.name||el.id||$target)});}catch(e){return JSON.stringify({done:false,detail:String(e)});}})()
''';
    case 'submit':
      return '''
(function(){try{
var el=document.querySelector($target)||document.querySelector('form');
if(!el)return JSON.stringify({done:false,detail:'no form found'});
if(el.requestSubmit){el.requestSubmit();}
else if(el.submit){el.submit();}
else{var b=el.querySelector('button,input[type=submit]');if(b)b.click();}
return JSON.stringify({done:true,detail:'submitted '+(el.id||el.getAttribute('name')||'form')});}catch(e){return JSON.stringify({done:false,detail:String(e)});}})()
''';
    case 'scroll':
      final to = action.target.trim().toLowerCase();
      if (to == 'top') {
        return 'window.scrollTo(0,0); JSON.stringify({done:true,detail:"scrolled top"})';
      }
      if (to == 'bottom') {
        return 'window.scrollTo(0,document.body.scrollHeight); JSON.stringify({done:true,detail:"scrolled bottom"})';
      }
      final sel = _jsStr(action.target.trim());
      return '''
(function(){try{var el=document.querySelector($sel);if(!el)return JSON.stringify({done:false,detail:'not found: '+$sel});
el.scrollIntoView({block:'center'});return JSON.stringify({done:true,detail:'scrolled to '+$sel});}catch(e){return JSON.stringify({done:false,detail:String(e)});}})()
''';
    default:
      return 'JSON.stringify({done:false,detail:"unknown action"})';
  }
}
