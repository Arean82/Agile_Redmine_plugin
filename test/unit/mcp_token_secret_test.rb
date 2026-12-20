# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The MCP token is encrypted in the plugin settings, so a database dump or a
# settings export does not hand over a working credential in clear text. A token
# written before encryption existed keeps working.
class McpTokenSecretTest < ActiveSupport::TestCase

  def setup
    @previous = Setting.plugin_Agile_Redmine_plugin
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @previous
  end

  def test_a_token_survives_a_round_trip
    stored = Scrum::Secret.encrypt('abc123')

    assert_not_equal 'abc123', stored
    assert_equal 'abc123', Scrum::Secret.decrypt(stored)
  end

  def test_a_plain_value_is_read_as_it_is
    assert_equal 'plain-token', Scrum::Secret.decrypt('plain-token')
  end

  def test_an_empty_value_stays_empty
    assert_equal '', Scrum::Secret.encrypt('')
    assert_equal '', Scrum::Secret.decrypt('')
  end

  def test_encrypted_recognises_its_own_output_only
    assert Scrum::Secret.encrypted?(Scrum::Secret.encrypt('abc123'))
    refute Scrum::Secret.encrypted?('plain-token')
    refute Scrum::Secret.encrypted?('')
  end

  def test_a_tampered_value_is_not_encrypted
    refute Scrum::Secret.encrypted?("#{Scrum::Secret.encrypt('abc123')}x")
  end

  def test_the_setting_reads_an_encrypted_value
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge(
      'mcp_token' => Scrum::Secret.encrypt('secret-token'))

    assert_equal 'secret-token', Scrum::Setting.mcp_token
  end

  def test_the_setting_reads_a_value_stored_before_encryption
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge('mcp_token' => 'legacy-token')

    assert_equal 'legacy-token', Scrum::Setting.mcp_token
  end

  def test_protect_mcp_token_encrypts_a_clear_text_value_once
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge('mcp_token' => 'clear-token')

    Scrum::Setting.protect_mcp_token!
    stored = Setting.plugin_Agile_Redmine_plugin['mcp_token'].to_s
    assert Scrum::Secret.encrypted?(stored)
    assert_equal 'clear-token', Scrum::Setting.mcp_token

    Scrum::Setting.protect_mcp_token!
    assert_equal stored, Setting.plugin_Agile_Redmine_plugin['mcp_token']
  end

end
