#!/usr/bin/env ruby
# frozen_string_literal: true

# juntar_pdfs.rb
#
# Para cada subpasta de <pasta_raiz>, junta os PDFs em ordem natural em um
# único arquivo <nome_da_subpasta>.pdf, comprimido com GhostScript se disponível.
#
# Uso:
#   ruby juntar_pdfs.rb <pasta_raiz> [--output <pasta_saida>]

require 'optparse'
require 'fileutils'
require 'tmpdir'
require 'open3'

# Qualidade do GhostScript: 'printer' (padrão), 'ebook' ou 'screen'
GS_QUALITY = 'printer'

def info(msg)  = puts("[INFO]  #{msg}")
def ok(msg)    = puts("[ OK ]  #{msg}")
def aviso(msg) = $stderr.puts("[AVISO] #{msg}")
def erro(msg)  = $stderr.puts("[ERRO]  #{msg}")

# Ordena por blocos numéricos: ["a_10", "a_2", "a_1"] -> ["a_1", "a_2", "a_10"]
def ordem_natural(lista)
  lista.sort_by do |s|
    s.scan(/\d+|\D+/).map { |p| p =~ /\A\d+\z/ ? [0, p.to_i, ''] : [1, 0, p.downcase] }
  end
end

def comando_disponivel?(nome)
  system("command -v #{nome} > /dev/null 2>&1")
end

def juntar(pdfs, destino)
  if pdfs.size == 1
    FileUtils.cp(pdfs.first, destino)
    return true
  end

  _out, err, status = Open3.capture3('qpdf', '--empty', '--pages', *pdfs, '--', destino)
  return true if status.success?

  erro "  qpdf falhou: #{err.strip}"
  false
end

def comprimir(entrada, saida, gs_ok)
  unless gs_ok
    FileUtils.cp(entrada, saida)
    return
  end

  cmd = [
    'gs', '-sDEVICE=pdfwrite', '-dCompatibilityLevel=1.5',
    "-dPDFSETTINGS=/#{GS_QUALITY}", '-dNOPAUSE', '-dQUIET', '-dBATCH',
    '-dColorImageResolution=150', '-dGrayImageResolution=150', '-dMonoImageResolution=300',
    "-sOutputFile=#{saida}", entrada
  ]
  _out, err, status = Open3.capture3(*cmd)

  if status.success? && File.exist?(saida)
    antes  = File.size(entrada) / 1024.0
    depois = File.size(saida) / 1024.0
    if depois < antes
      info format('  Compressão: %.1f KB -> %.1f KB (%.1f%% menor)', antes, depois, (1 - depois / antes) * 100)
    else
      info format('  Compressão não reduziu o arquivo (%.1f KB -> %.1f KB); mantido o original.', antes, depois)
      FileUtils.cp(entrada, saida)
    end
  else
    aviso "  GhostScript falhou; salvo sem compressão. #{err.strip}"
    FileUtils.cp(entrada, saida)
  end
end

def processar_pasta(pasta, pasta_saida, gs_ok)
  nome = File.basename(pasta)
  info "Processando: #{nome}"

  pdfs = ordem_natural(Dir.glob(File.join(pasta, '*.{pdf,PDF}')))
  if pdfs.empty?
    aviso "  Nenhum PDF em #{nome}; pasta ignorada."
    return :vazia
  end

  pdfs.each { |f| info "    - #{File.basename(f)}" }

  Dir.mktmpdir("juntar_#{nome}_") do |tmp|
    unido = File.join(tmp, "#{nome}.pdf")
    return :falha unless juntar(pdfs, unido)

    destino = File.join(pasta_saida, "#{nome}.pdf")
    comprimir(unido, destino, gs_ok)
    ok "Salvo: #{destino}"
  end
  :ok
end

# ─── CLI ──────────────────────────────────────────────────────────────────────

opcoes = { output: nil }

parser = OptionParser.new do |o|
  o.banner = "Uso: ruby #{File.basename($PROGRAM_NAME)} <pasta_raiz> [--output <pasta_saida>]"
  o.on('-o', '--output DIR', 'Pasta de saída (padrão: <pasta_raiz>/merged)') { |d| opcoes[:output] = d }
  o.on('-h', '--help', 'Exibe esta ajuda') { puts o; exit }
end
parser.parse!

if ARGV.empty?
  erro 'Informe a pasta raiz.'
  puts parser
  exit 1
end

raiz = File.expand_path(ARGV[0])
unless Dir.exist?(raiz)
  erro "Pasta não encontrada: #{raiz}"
  exit 1
end

unless comando_disponivel?('qpdf')
  erro 'qpdf não encontrado. Instale com: sudo apt install qpdf'
  exit 1
end

gs_ok = comando_disponivel?('gs')
aviso 'GhostScript não encontrado; os PDFs serão salvos sem compressão.' unless gs_ok

saida = File.expand_path(opcoes[:output] || File.join(raiz, 'merged'))
FileUtils.mkdir_p(saida)

pastas = ordem_natural(
  Dir.glob(File.join(raiz, '*')).select { |p| File.directory?(p) }
).reject { |p| File.expand_path(p) == saida }

if pastas.empty?
  erro "Nenhuma subpasta em: #{raiz}"
  exit 1
end

puts '=' * 60
puts "Pasta raiz : #{raiz}"
puts "Saída      : #{saida}"
puts "Subpastas  : #{pastas.size}"
puts '=' * 60

resultados = Hash.new { |h, k| h[k] = [] }
pastas.each do |p|
  resultados[processar_pasta(p, saida, gs_ok)] << p
  puts
end

puts '=' * 60
puts "Concluídas : #{resultados[:ok].size}"
puts "Vazias     : #{resultados[:vazia].size}"
puts "Falhas     : #{resultados[:falha].size}"
resultados[:falha].each { |p| puts "  - #{p}" }

exit(resultados[:falha].empty? ? 0 : 1)
