# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # A spreadsheet runs a cell that starts with =, +, -, @, a tab or a carriage
  # return as a formula. Prefixing it with an apostrophe leaves the text readable
  # in a plain CSV reader and stops the formula from executing in Excel, Sheets
  # or LibreOffice. Only text is touched: prefixing a number such as -5 would
  # corrupt the value.
  module CsvSanitizer

    DANGEROUS_PREFIXES = ['=', '+', '-', '@', "\t", "\r"].freeze
    GUARD = "'"

    def self.cell(value)
      return value unless value.is_a?(String)
      return value if value.empty?
      return value unless DANGEROUS_PREFIXES.include?(value[0])
      "#{GUARD}#{value}"
    end

    def self.row(values)
      values.map { |value| cell(value) }
    end

  end
end
