# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Guards the settings page structure: the global Agile configuration has to live
# on its own tab, every top-level fieldset has to declare which tab it belongs
# to, and the JS that switches tabs reads that attribute. A fieldset without the
# attribute is invisible on every tab, so this test is what catches that.
class ScrumSettingsTabsTest < ActiveSupport::TestCase

  PARTIAL = File.expand_path('../../../app/views/settings/_scrum_settings.html.erb', __FILE__)
  TAB_GROUPS = %w(general board charts agile).freeze

  def source
    @source ||= File.read(PARTIAL)
  end

  def top_level_fieldsets
    @top_level_fieldsets ||= begin
      result = []
      depth = 0
      source.each_line do |line|
        opens = line.scan('<fieldset').size
        closes = line.scan('</fieldset>').size
        if opens > 0 && depth == 0
          tag = line.split('<fieldset', 2)[1].to_s.split('>').first.to_s
          result << tag
        end
        depth += opens - closes
      end
      result
    end
  end

  def tab_of(tag)
    marker = 'data-scrum-tab="'
    return nil unless tag.include?(marker)

    tag.split(marker, 2)[1].split('"', 2).first
  end

  def test_every_tab_has_an_anchor
    TAB_GROUPS.each do |group|
      assert_includes source, %(data-scrum-tab="#{group}">),
                      "no tab anchor for #{group}"
    end
  end

  def test_every_top_level_fieldset_declares_its_tab
    assert_equal 7, top_level_fieldsets.size
    untagged = top_level_fieldsets.reject { |tag| TAB_GROUPS.include?(tab_of(tag)) }
    assert_equal [], untagged, 'fieldsets without a known data-scrum-tab'
  end

  def test_every_tab_has_at_least_one_fieldset
    groups = top_level_fieldsets.map { |tag| tab_of(tag) }
    TAB_GROUPS.each { |group| assert_includes groups, group, "no fieldset for #{group}" }
  end

  def test_agile_fieldset_is_the_last_one_and_precedes_the_footer
    assert_equal 'agile', tab_of(top_level_fieldsets.last)
    agile_fieldset = source.index('<fieldset class="box tabular" data-scrum-tab="agile"')
    assert_not_nil agile_fieldset
    assert agile_fieldset < source.index('common/scrum_footer'),
           'the Agile fieldset renders after the plugin footer'
  end

  def test_every_declared_setting_has_a_form_control
    init = File.read(File.expand_path('../../../init.rb', __FILE__), encoding: 'utf-8')
    start = init.index(':default => {')
    assert_not_nil start, 'init.rb no longer declares the settings block'

    depth = 0
    finish = nil
    init[start..].each_char.with_index do |ch, offset|
      next unless depth.positive? || ch == '{'

      depth += 1 if ch == '{'
      depth -= 1 if ch == '}'
      if depth.zero?
        finish = start + offset
        break
      end
    end
    assert_not_nil finish, 'the settings block in init.rb is not closed'

    keys = (init[start..finish].scan(/:([a-z_0-9]+) =>/).flatten.uniq - ['default'])
    missing = keys.reject { |key| source.include?("settings[#{key}]") }

    assert_not_empty keys
    assert_equal [], missing, 'These settings keys have no field on the settings page'
  end

  def test_tab_label_exists_in_every_locale
    files = Dir[File.expand_path('../../../config/locales/*.yml', __FILE__)]
    assert_equal 14, files.size
    files.each do |file|
      keys = YAML.load_file(file).values.first
      assert keys.key?('label_setting_tab_agile_global'), "missing tab label in #{File.basename(file)}"
      assert_equal keys.keys.size, YAML.load_file(files.first).values.first.keys.size,
                   "key count differs in #{File.basename(file)}"
    end
  end
end
