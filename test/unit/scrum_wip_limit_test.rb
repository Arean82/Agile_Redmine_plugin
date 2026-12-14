# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumWipLimitTest < ActiveSupport::TestCase
  def test_wip_limit_for_unset_falls_back_to_global_limit
    assert_equal Scrum::Setting.wip_limit, Scrum::Setting.wip_limit_for(999)
  end

  def test_wip_limit_for_configured_status
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limits' => { '2' => '3' } } do
      assert_equal 3, Scrum::Setting.wip_limit_for(2)
      assert_equal 3, Scrum::Setting.wip_limit_for('2')
      assert_equal Scrum::Setting.wip_limit, Scrum::Setting.wip_limit_for(5)
    end
  end
end
