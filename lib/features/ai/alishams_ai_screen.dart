import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_colors.dart';
import '../../widgets/icon8_glyph.dart';

class AlishamsAiScreen extends StatefulWidget {
  const AlishamsAiScreen({super.key, this.conversationId});

  final String? conversationId;

  @override
  State<AlishamsAiScreen> createState() => _AlishamsAiScreenState();
}

class _AlishamsAiScreenState extends State<AlishamsAiScreen> {
  static const _publicKey = 'sb_publishable_UW2Wzzp8Y-KKd82nZHQUKA_RGl876RB';
  static const _vpnEndpoint = 'https://srfldjfrzmtnlabusssq.supabase.co/functions/v1/vpn-status';
  static const _aiEndpoint = 'https://ai.alishams.ir/chat';

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _http = HttpClient();
  final List<Map<String, String>> _messages = [];
  final List<Map<String, String>> _history = [];

  String? _conversationId;
  bool _loadingHistory = true;
  bool _sending = false;
  bool _vpnRequired = false;
  bool _vpnChecking = true;
  String? _notice;

  SupabaseClient get _supabase => Supabase.instance.client;
  User? get _user => _supabase.auth.currentUser;

  @override
  void initState() {
    super.initState();
    _restoreConversation();
    _checkVpnRequirement();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _http.close(force: true);
    super.dispose();
  }

  Future<void> _checkVpnRequirement() async {
    try {
      final request = await _http.getUrl(Uri.parse(_vpnEndpoint));
      request.headers.set('apikey', _publicKey);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final data = jsonDecode(await response.transform(utf8.decoder).join());
      if (!mounted || data is! Map || data['ok'] != true) return;
      setState(() => _vpnRequired = data['is_vpn'] != true);
    } catch (_) {
      // If the status service is unavailable, let the AI endpoint decide.
    } finally {
      if (mounted) {
        setState(() {
          _vpnChecking = false;
          if (_notice == 'در حال بررسی وضعیت اتصال…') _notice = null;
        });
      }
    }
  }

  Future<void> _restoreConversation() async {
    final user = _user;
    if (user == null) {
      if (mounted) {
        setState(() {
          _loadingHistory = false;
          _notice = 'برای استفاده از Alishams AI ابتدا وارد حساب کاربری شو.';
        });
      }
      return;
    }
    try {
      final latest = widget.conversationId == null
          ? await _supabase
              .from('ai_conversations')
              .select('id')
              .eq('user_id', user.id)
              .order('last_message_at', ascending: false)
              .limit(1)
              .maybeSingle()
          : await _supabase
              .from('ai_conversations')
              .select('id')
              .eq('user_id', user.id)
              .eq('id', widget.conversationId!)
              .maybeSingle();
      final id = latest?['id']?.toString();
      if (id == null || id.isEmpty) return;
      final rows = await _supabase
          .from('ai_messages')
          .select('role,content')
          .eq('conversation_id', id)
          .order('created_at', ascending: true)
          .limit(2000);
      if (!mounted) return;
      _conversationId = id;
      _messages
        ..clear()
        ..addAll(rows.map((row) => {
              'role': row['role'].toString(),
              'content': row['content'].toString(),
            }));
      _history
        ..clear()
        ..addAll(_messages.map((item) => Map<String, String>.from(item)));
      if (_history.length > 6) {
        _history.removeRange(0, _history.length - 6);
      }
      _notice = 'آخرین مکالمه حساب بارگذاری شد. تاریخچه قابل حذف نیست.';
    } catch (error) {
      _notice = 'بازیابی تاریخچه انجام نشد. اتصال حساب را بررسی کن.';
    } finally {
      if (mounted) {
        setState(() => _loadingHistory = false);
        _scrollToBottom();
      }
    }
  }

  Future<String> _ensureConversation(String firstMessage) async {
    if (_conversationId != null) return _conversationId!;
    final user = _user;
    if (user == null) throw StateError('ابتدا وارد حساب کاربری شو.');
    final created = await _supabase
        .from('ai_conversations')
        .insert({
          'user_id': user.id,
          'title': firstMessage.substring(0, firstMessage.length > 72 ? 72 : firstMessage.length),
        })
        .select('id')
        .single();
    _conversationId = created['id'].toString();
    return _conversationId!;
  }

  Future<bool> _saveMessage(String role, String content) async {
    try {
      final user = _user;
      if (user == null) return false;
      final conversationId = await _ensureConversation(content);
      await _supabase.from('ai_messages').insert({
        'conversation_id': conversationId,
        'user_id': user.id,
        'role': role,
        'content': content,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _send() async {
    final message = _input.text.trim();
    if (message.isEmpty || _sending) {
      return;
    }
    if (_user == null) {
      setState(() => _notice = 'برای استفاده از دستیار، ابتدا وارد حساب کاربری شو.');
      return;
    }
    if (_vpnChecking) {
      setState(() => _notice = 'در حال بررسی وضعیت اتصال…');
      return;
    }
    if (_vpnRequired) {
      setState(() => _notice = 'برای مکالمه با Alishams AI، VPN را روشن کن. سایر بخش‌های اپلیکیشن بدون VPN قابل استفاده‌اند.');
      return;
    }

    _input.clear();
    setState(() {
      _sending = true;
      _notice = 'در حال اتصال به دستیار هوشمند…';
      _messages.add({'role': 'user', 'content': message});
    });
    _scrollToBottom();

    final userSaved = await _saveMessage('user', message);
    final answer = StringBuffer();
    try {
      final request = await _http.postUrl(Uri.parse(_aiEndpoint));
      request.headers.contentType = ContentType.json;
      request.headers.set('Origin', 'https://alishams.ir');
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream, application/json');
      request.add(utf8.encode(jsonEncode({
        'message': message,
        'history': _history,
      })));
      final response = await request.close();
      final contentType = response.headers.contentType?.mimeType ?? '';

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          contentType == 'text/event-stream') {
        if (mounted) {
          setState(() {
            _messages.add({'role': 'assistant', 'content': ''});
            _notice = 'در حال دریافت پاسخ…';
          });
        }
        await for (final line in response.transform(utf8.decoder).transform(const LineSplitter())) {
          if (!line.startsWith('data:')) continue;
          final raw = line.substring(5).trim();
          if (raw.isEmpty || raw == '[DONE]') continue;
          try {
            final item = jsonDecode(raw);
            dynamic delta;
            if (item is Map) {
              final choices = item['choices'];
              if (choices is List && choices.isNotEmpty) {
                final choice = choices.first;
                final choiceDelta = choice is Map ? choice['delta'] : null;
                delta = choiceDelta is Map ? choiceDelta['content'] : choiceDelta;
              }
              final rawDelta = item['delta'];
              delta ??= rawDelta is Map ? rawDelta['content'] : rawDelta;
              delta ??= item['response'];
            }
            if (delta is String && delta.isNotEmpty) {
              answer.write(delta);
              if (mounted) {
                setState(() => _messages.last['content'] = answer.toString());
                _scrollToBottom();
              }
            }
            if (item is Map && item['error'] != null) {
              throw const HttpException('پاسخ سرویس هوش مصنوعی با خطا روبه‌رو شد.');
            }
          } on FormatException {
            // Ignore non-JSON keep-alive or comment frames.
          }
        }
      } else {
        final body = await response.transform(utf8.decoder).join();
        Map<String, dynamic> data = {};
        try {
          data = Map<String, dynamic>.from(jsonDecode(body) as Map);
        } catch (_) {}
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException(data['message']?.toString() ?? 'سرویس هوش مصنوعی در دسترس نیست.');
        }
        answer.write(data['answer']?.toString() ?? '');
      }

      final finalAnswer = answer.toString().trim();
      if (finalAnswer.isEmpty) {
        throw const HttpException('پاسخی دریافت نشد. لطفاً دوباره تلاش کن.');
      }
      if (mounted) {
        if (_messages.isNotEmpty && _messages.last['role'] == 'assistant') {
          setState(() => _messages.last['content'] = finalAnswer);
        } else {
          setState(() => _messages.add({'role': 'assistant', 'content': finalAnswer}));
        }
      }
      _history
        ..add({'role': 'user', 'content': message})
        ..add({'role': 'assistant', 'content': finalAnswer});
      if (_history.length > 6) _history.removeRange(0, _history.length - 6);
      final assistantSaved = await _saveMessage('assistant', finalAnswer);
      if (mounted) {
        setState(() => _notice = userSaved && assistantSaved
            ? 'مکالمه در حساب کاربری ذخیره شد و قابل حذف نیست.'
            : 'پاسخ دریافت شد، اما ذخیره تاریخچه کامل نشد. وضعیت حساب را بررسی کن.');
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          if (_messages.isNotEmpty && _messages.last['role'] == 'assistant' && _messages.last['content'] == '') {
            _messages.removeLast();
          }
          _messages.add({
            'role': 'assistant',
            'content': 'ارتباط با دستیار برقرار نشد. اتصال اینترنت و وضعیت VPN را بررسی کن و دوباره تلاش کن.',
          });
          _notice = error.toString().replaceFirst('HttpException: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _newConversation() {
    if (_sending) return;
    setState(() {
      _conversationId = null;
      _messages.clear();
      _history.clear();
      _notice = 'مکالمه تازه آغاز شد. مکالمه‌های قبلی در حساب باقی می‌مانند.';
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon8Glyph(name: 'bot', size: 25, color: Color(0xFFB8F36B), fallback: Icons.smart_toy_rounded),
              const SizedBox(width: 9),
              const Text('Alishams AI'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'مکالمه جدید',
              onPressed: _sending ? null : _newConversation,
              icon: const Icon(Icons.add_comment_outlined),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_vpnRequired)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFFB8F36B).withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFFB8F36B).withValues(alpha: .26)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon8Glyph(name: 'vpn', size: 25, color: Color(0xFFB8F36B), fallback: Icons.vpn_lock_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'برای مکالمه با Alishams AI، VPN را روشن کن. سایر بخش‌های اپلیکیشن بدون VPN قابل استفاده‌اند.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.ink, height: 1.8),
                      ),
                    ),
                  ],
                ),
              ),
            if (_notice != null && !_vpnRequired)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(_notice!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted), textAlign: TextAlign.center),
              ),
            Expanded(
              child: _loadingHistory
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? _emptyState(c)
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final item = _messages[index];
                            final isUser = item['role'] == 'user';
                            return Align(
                              alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .84),
                                margin: const EdgeInsets.only(bottom: 11),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                decoration: BoxDecoration(
                                  color: isUser ? const Color(0xFF57399A) : c.surface,
                                  borderRadius: BorderRadius.only(
                                    topRight: const Radius.circular(17),
                                    topLeft: const Radius.circular(17),
                                    bottomRight: Radius.circular(isUser ? 5 : 17),
                                    bottomLeft: Radius.circular(isUser ? 17 : 5),
                                  ),
                                  border: Border.all(color: isUser ? const Color(0xFF9874E5) : c.line),
                                ),
                                child: SelectableText(
                                  item['content'] ?? '',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: isUser ? Colors.white : c.ink,
                                    height: 1.85,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
            if (_notice != null && _vpnRequired == false && _notice!.isNotEmpty)
              const SizedBox.shrink(),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        enabled: !_sending && !_vpnRequired,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'سؤالت رو اینجا بنویس...',
                          counterText: '',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending || _vpnRequired ? null : _send,
                      style: IconButton.styleFrom(
                        backgroundColor: c.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(46, 46),
                      ),
                      icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(AppColors c) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: c.primary.withValues(alpha: .25)),
                ),
                child: const Center(child: Icon8Glyph(name: 'bot', size: 48, color: Color(0xFFB8F36B), fallback: Icons.smart_toy_rounded)),
              ),
              const SizedBox(height: 17),
              Text('دستیار هوشمند استودیو', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              Text(
                'درباره خدمات، ابزارها، طراحی، برنامه‌نویسی و موضوعات مختلف سؤال بپرس.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, height: 1.8),
              ),
            ],
          ),
        ),
      );
}
