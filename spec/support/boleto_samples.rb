# frozen_string_literal: true

# Boletos de teste. Os dados fixos vêm de documentos oficiais; os demais são
# montados aqui, com um cálculo de dígito próprio dos testes, para a gem não
# validar a própria conta.
module BoletoSamples
  # Exemplo do manual "Código de Barras - Cobrança" do Santander (v36).
  SANTANDER_BARCODE = "03398204600000273719028203356661245780020101"
  SANTANDER_LINE = "03399.02827 03356.661243 57800.201014 8 20460000027371"

  def self.mod10(digits)
    products = digits.reverse.each_char.with_index.map { |char, i| (char.to_i * (i.even? ? 2 : 1)).digits.sum }
    (10 - (products.sum % 10)) % 10
  end

  def self.bank_check_digit(digits)
    weights = [2, 3, 4, 5, 6, 7, 8, 9].cycle
    check = 11 - (digits.reverse.each_char.sum { |char| char.to_i * weights.next } % 11)
    check > 9 ? 1 : check
  end

  # @return [String] um código de barras de cobrança com o dígito geral correto
  def self.bank_barcode(bank: "001", currency: "9", factor: "1000", amount: "0000015000", free_field: "1" * 25)
    head = "#{bank}#{currency}"
    tail = "#{factor}#{amount}#{free_field}"
    "#{head}#{bank_check_digit(head + tail)}#{tail}"
  end

  # @return [String] os 47 dígitos da linha de um código de barras de cobrança
  def self.bank_line(barcode)
    fields = [barcode[0, 4] + barcode[19, 5], barcode[24, 10], barcode[34, 10]]
    "#{fields.map { |field| "#{field}#{mod10(field)}" }.join}#{barcode[4]}#{barcode[5, 14]}"
  end

  def self.mod11(digits)
    weights = [2, 3, 4, 5, 6, 7, 8, 9].cycle
    rest = digits.reverse.each_char.sum { |char| char.to_i * weights.next } % 11
    { 0 => 0, 1 => 0, 10 => 1 }.fetch(rest, 11 - rest)
  end

  # Identificadores 6 e 7 usam o módulo 10; 8 e 9, o módulo 11.
  def self.collection_digit(identifier, digits)
    %w[6 7].include?(identifier) ? mod10(digits) : mod11(digits)
  end

  # @return [String] um código de barras de arrecadação com o dígito geral correto
  def self.collection_barcode(segment: "3", identifier: "6", amount: "00000015000", rest: "1234#{'5' * 25}")
    head = "8#{segment}#{identifier}"
    tail = "#{amount}#{rest}"
    "#{head}#{collection_digit(identifier, head + tail)}#{tail}"
  end

  # @return [String] os 48 dígitos da linha de um código de barras de arrecadação
  def self.collection_line(barcode)
    barcode.scan(/\d{11}/).map { |field| "#{field}#{collection_digit(barcode[2], field)}" }.join
  end
end
