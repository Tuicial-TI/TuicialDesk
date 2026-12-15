// Tuicial Desk: botao "Verificar atualizacoes" (Windows).
//
// Consulta a release marcada como Latest em github.com/Tuicial-TI/TuicialDesk,
// compara com C:\ProgramData\TuicialDesk\versao.txt e, se houver versao nova,
// dispara a tarefa agendada "TuicialDesk - Atualizar" (roda como SYSTEM, baixa,
// confere o SHA256 e reinstala). Quem instala de verdade e sempre a tarefa:
// o botao so adianta o que ela ja faria sozinha.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _repo = 'Tuicial-TI/TuicialDesk';
const _tarefa = 'TuicialDesk - Atualizar';
const _versaoArq = r'C:\ProgramData\TuicialDesk\versao.txt';

class TuicialBotaoAtualizar extends StatefulWidget {
  const TuicialBotaoAtualizar({Key? key}) : super(key: key);

  @override
  State<TuicialBotaoAtualizar> createState() => _TuicialBotaoAtualizarState();
}

class _TuicialBotaoAtualizarState extends State<TuicialBotaoAtualizar> {
  bool _verificando = false;
  bool _hover = false;
  String _atual = '';
  String? _nova; // preenchida pela checagem silenciosa ao abrir

  @override
  void initState() {
    super.initState();
    _atual = _versaoInstalada();
    // Checagem silenciosa: so destaca o botao se houver versao nova. Erro = fica quieto.
    Future.delayed(const Duration(seconds: 3), () async {
      try {
        final v = await _versaoMaisRecente();
        if (mounted && _atual.isNotEmpty && v != _atual) {
          setState(() => _nova = v);
        }
      } catch (_) {}
    });
  }

  // "tuicial-1.5.3-r4" -> "1.5.3 · r4"
  String _bonita(String tag) =>
      tag.replaceFirst('tuicial-', '').replaceFirst(RegExp(r'-(?=r\d+$)'), ' · ');

  String _versaoInstalada() {
    try {
      return File(_versaoArq).readAsStringSync().trim();
    } catch (_) {
      return '';
    }
  }

  Future<String> _versaoMaisRecente() async {
    final resp = await http.get(
      Uri.parse('https://api.github.com/repos/$_repo/releases/latest'),
      headers: {
        'User-Agent': 'TuicialDesk-App',
        'Accept': 'application/vnd.github+json',
      },
    ).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw 'GitHub respondeu ${resp.statusCode}';
    }
    final tag = (jsonDecode(resp.body)['tag_name'] ?? '').toString();
    if (tag.isEmpty) throw 'resposta sem versao';
    return tag;
  }

  Future<void> _aviso(String titulo, String texto) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmar(String titulo, String texto) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Atualizar agora'),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _verificar() async {
    if (_verificando) return;
    setState(() => _verificando = true);
    try {
      final atual = _versaoInstalada();
      String nova = '';
      try {
        nova = await _versaoMaisRecente();
      } catch (e) {
        await _aviso('Verificar atualizações',
            'Não foi possível consultar as atualizações. Verifique a internet e tente de novo.\n\n($e)');
        return;
      }
      if (!mounted) return;
      setState(() {
        _atual = atual;
        _nova = (nova == atual) ? null : nova;
      });
      if (nova == atual) {
        await _aviso('Verificar atualizações',
            'O Tuicial Desk já está na versão mais recente (${_bonita(nova)}).');
        return;
      }
      final ok = await _confirmar(
          'Nova versão disponível',
          'Versão nova: ${_bonita(nova)}\n'
              'Versão instalada: ${atual.isEmpty ? "desconhecida" : _bonita(atual)}\n\n'
              'O Tuicial Desk vai fechar e abrir de novo sozinho em alguns minutos. '
              'Se houver alguém conectado, a conexão cai.');
      if (!ok || !mounted) return;
      ProcessResult r;
      try {
        r = await Process.run('schtasks', ['/run', '/tn', _tarefa]);
      } catch (e) {
        r = ProcessResult(0, 1, '', e.toString());
      }
      if (!mounted) return;
      if (r.exitCode == 0) {
        await _aviso('Atualizando',
            'Atualização iniciada. Em alguns minutos o Tuicial Desk fecha e abre de novo já atualizado. Não desligue o computador.');
      } else {
        await _aviso('Verificar atualizações',
            'Não foi possível iniciar a atualização neste PC. '
                'Peça para a TI rodar o instalar-tuicialdesk.bat aqui.\n\n'
                '(${r.stderr.toString().trim()})');
      }
    } finally {
      if (mounted) setState(() => _verificando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final texto = tema.textTheme.titleLarge?.color ?? Colors.white;
    const azul = Color(0xFF0071FF); // MyTheme.accent
    const verde = Color(0xFF22C55E);
    final temNova = _nova != null;
    final destaque = temNova ? verde : azul;

    final fundo = temNova
        ? verde.withOpacity(_hover ? 0.20 : 0.12)
        : texto.withOpacity(_hover ? 0.07 : 0.035);
    final borda = temNova
        ? verde.withOpacity(0.45)
        : texto.withOpacity(_hover ? 0.14 : 0.08);

    final titulo = _verificando
        ? 'Verificando...'
        : temNova
            ? 'Atualizar agora'
            : 'Verificar atualizações';
    final subtitulo = temNova
        ? 'Nova versão ${_bonita(_nova!)}'
        : _atual.isEmpty
            ? 'Tuicial Desk'
            : 'Versão ${_bonita(_atual)}';

    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 11, top: 18, bottom: 8),
      child: MouseRegion(
        cursor: _verificando ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: _verificando ? null : _verificar,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: fundo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borda, width: 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: destaque.withOpacity(0.16),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: _verificando
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: destaque))
                      : Icon(
                          temNova
                              ? Icons.download_rounded
                              : Icons.sync_rounded,
                          size: 17,
                          color: destaque),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: texto.withOpacity(0.92),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: temNova
                              ? verde
                              : texto.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
