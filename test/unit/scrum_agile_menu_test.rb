# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumAgileMenuTest < ActiveSupport::TestCase
  def test_location_defaults_to_top_menu
    with_settings :plugin_Agile_Redmine_plugin => {} do
      assert_equal 'top_menu', Scrum::Setting.agile_menu_location
    end
  end

  def test_location_accepts_every_supported_value
    %w(top_menu account_menu admin_menu none).each do |location|
      with_settings :plugin_Agile_Redmine_plugin => { 'agile_menu_location' => location } do
        assert_equal location, Scrum::Setting.agile_menu_location
      end
    end
  end

  def test_unknown_location_falls_back_to_top_menu
    with_settings :plugin_Agile_Redmine_plugin => { 'agile_menu_location' => 'sidebar' } do
      assert_equal 'top_menu', Scrum::Setting.agile_menu_location
    end
  end

  def test_caption_is_configurable
    with_settings :plugin_Agile_Redmine_plugin => { 'agile_menu_caption' => 'Delivery' } do
      assert_equal 'Delivery', Scrum::Setting.agile_menu_caption
    end
  end
end
