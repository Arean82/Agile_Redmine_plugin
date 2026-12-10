# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# Redmine falls back to English, so a missing key is invisible in production but
# shows up as "translation missing" for anyone reading the locale file. Pin
# parity so a new English key forces a translation decision.
class LocaleCompletenessTest < ActiveSupport::TestCase

  LOCALES = %w(en es fr zh de pt-BR ja).freeze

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

  def test_translations_are_not_empty
    LOCALES.each do |code|
      keys_for(code).each do |key, value|
        assert value.to_s.strip != '', "#{code}.#{key} is blank"
      end
    end
  end

end
