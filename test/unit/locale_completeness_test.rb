# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Redmine falls back to English, so a missing key is invisible in production but
# shows up as "translation missing" for anyone reading the locale file. Pin
# parity so a new English key forces a translation decision.
class LocaleCompletenessTest < ActiveSupport::TestCase

  # Seven complete locales plus seven partial ones whose untranslated keys carry
  # the English text (Redmine falls back to English anyway). Every locale file
  # holds the same key set, so parity holds for all of them; the partial ones say
  # how many keys are really translated in their header comment.
  LOCALES = %w(en es fr zh de pt-BR ja cs hu it ko pt ru zh-TW).freeze
  BASE_LOCALES = %w(en es fr zh de pt-BR ja).freeze

  def locale_path(code)
    File.join(File.dirname(__FILE__), '..', '..', 'config', 'locales', "#{code}.yml")
  end

  def flatten(node, prefix = nil)
    return {prefix => node} unless node.is_a?(Hash)
    node.each_with_object({}) do |(key, value), result|
      path = prefix ? "#{prefix}.#{key}" : key.to_s
      result.merge!(flatten(value, path))
    end
  end

  def keys_for(code)
    data = YAML.load_file(locale_path(code)).fetch(code)
    flatten(data)
  end

  def test_every_locale_defines_the_same_keys
    reference = keys_for('en').keys.sort
    LOCALES.each do |code|
      keys = keys_for(code).keys.sort
      assert_equal [], reference - keys, "#{code} is missing keys"
      assert_equal [], keys - reference, "#{code} defines keys English does not"
    end
  end

  def header_counts(code)
    path = locale_path(code)
    match = File.readlines(path, encoding: 'utf-8').first(5).join.match(/Partially translated: (\d+) of (\d+)/)
    match ? [match[1].to_i, match[2].to_i] : nil
  end

  def header_translated_count(code)
    header_counts(code)&.first
  end

  def actual_translated_count(code)
    english = keys_for('en')
    keys_for(code).count { |key, value| value != english[key] }
  end

  def test_partial_locales_state_their_real_translated_count
    total_keys = keys_for('en').size
    (LOCALES - BASE_LOCALES).each do |code|
      stated = header_translated_count(code)
      assert_not_nil stated, "#{code}.yml does not state how many keys are translated"
      actual = actual_translated_count(code)
      assert_equal stated.to_i, actual,
                   "#{code}.yml claims #{stated} translated keys but #{actual} differ from English"
      assert_equal total_keys, header_counts(code).last,
                   "#{code}.yml states the wrong total number of keys"
    end
  end

  def test_translations_are_not_empty
    LOCALES.each do |code|
      keys_for(code).each do |key, value|
        assert value.to_s.strip != '', "#{code}.#{key} is blank"
      end
    end
  end

end
