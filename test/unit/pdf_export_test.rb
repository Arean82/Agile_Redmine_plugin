# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class PdfExportTest < ActiveSupport::TestCase

  def test_renders_a_pdf_document
    pdf = Scrum::PdfExport.table('Sprint', ['ID', 'Subject'], [[1, 'First card']])
    assert pdf.start_with?('%PDF')
  end

  def test_column_widths_fill_the_page
    widths = Scrum::PdfExport.column_widths(8, 277.0)
    assert_equal 8, widths.size
    assert_in_delta 277.0, widths.sum, 0.01
    assert widths[2] > widths[0], 'the subject column should be the widest'
  end

  def test_long_values_are_clipped
    assert_equal 60, Scrum::PdfExport.clip('x' * 200).length
    assert_equal 'short', Scrum::PdfExport.clip('short')
  end

end
