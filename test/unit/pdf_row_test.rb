# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class PdfRowTest < ActiveSupport::TestCase

  def test_a_short_row_is_padded_to_the_header_width
    assert_equal [1, nil, nil], Scrum::PdfExport.normalise_row([1], 3)
  end

  def test_a_long_row_is_truncated_to_the_header_width
    assert_equal [1, 2], Scrum::PdfExport.normalise_row([1, 2, 3, 4], 2)
  end

  def test_a_nil_row_becomes_empty_cells
    assert_equal [nil, nil], Scrum::PdfExport.normalise_row(nil, 2)
  end

  def test_ragged_rows_still_render
    pdf = Scrum::PdfExport.table('Probe', ['A', 'B'], [[1, 2, 3], [1]])
    assert pdf.start_with?('%PDF')
  end

end
