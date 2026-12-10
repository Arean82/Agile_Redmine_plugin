# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require 'redmine/export/pdf'

module Scrum
  # Tabular PDF built on Redmine's own ITCPDF, the same base class core uses for
  # the issue, Gantt and wiki PDF exports. No extra gem is involved.
  class PdfExport

    MARGIN = 10
    ROW_HEIGHT = 6
    MAX_CELL_CHARS = 60

    def self.table(title, headers, rows, orientation = 'L')
      pdf = Redmine::Export::PDF::ITCPDF.new(User.current.language, orientation)
      pdf.set_title(title)
      pdf.alias_nb_pages
      pdf.footer_date = I18n.l(User.current.today)
      pdf.add_page

      pdf.SetFontStyle('B', 11)
      pdf.RDMCell(0, 8, title, 0, 1, 'L')
      pdf.SetFontStyle('', 7)
      pdf.RDMCell(0, 5, I18n.l(User.current.today), 0, 1, 'L')
      pdf.ln(2)

      width = pdf.get_page_width - (2 * MARGIN)
      column_count = headers.size
      widths = column_widths(column_count, width)

      pdf.SetFontStyle('B', 7)
      headers.each_with_index do |header, index|
        pdf.RDMCell(widths[index], ROW_HEIGHT, header.to_s, 1, 0, 'C', true)
      end
      pdf.ln

      pdf.SetFontStyle('', 7)
      rows.each do |row|
        cells = normalise_row(row, column_count)
        cells.each_with_index do |value, index|
          pdf.RDMCell(widths[index], ROW_HEIGHT, clip(value), 1, 0, 'L')
        end
        pdf.ln
      end

      pdf.output
    end

    # Every column but the subject one is fixed; the subject takes what is left,
    # so the widths always add up to the printable width.
    def self.column_widths(column_count, total)
      return [] if column_count.zero?
      subject = [2, column_count - 1].min
      narrow = total * 0.1
      wide = total - (narrow * (column_count - 1))
      Array.new(column_count) { |index| index == subject ? wide : narrow }
    end

    # A ragged row would silently lose cells or leave columns blank, so it is
    # padded or truncated to the header width instead.
    def self.normalise_row(row, column_count)
      cells = Array(row).first(column_count)
      cells += [nil] * (column_count - cells.size)
      cells
    end

    def self.clip(value)
      text = value.to_s
      text.length > MAX_CELL_CHARS ? "#{text[0, MAX_CELL_CHARS - 1]}…" : text
    end

  end
end
