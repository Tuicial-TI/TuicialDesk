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
      if (nova == atual) {
        await _aviso('Verificar atualizações',
            'O Tuicial Desk já está na versão mais recente ($nova).');
        return;
      }
      final ok = await _confirmar(
          'Nova versão disponível',
          'Versão nova: $nova\n'
              'Versão instalada: ${atual.isEmpty ? "desconhecida" : atual}\n\n'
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
    final cor = Theme.of(context).textTheme.titleLarge?.color?.withOpacity(0.6);
    return Padding(
      padding: const EdgeInsets.only(left: 14, top: 16),
      child: Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _verificando ? null : _verificar,
        icon: _verificando
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.system_update_alt, size: 18, color: cor),
        label: Text(
          _verificando ? 'Verificando...' : 'Verificar atualizações',
          style: TextStyle(fontSize: 13, color: cor),
        ),
      ),
      ),
    );
  }
}
