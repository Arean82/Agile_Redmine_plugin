# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# demo:configure writes installation-wide plugin settings, so demo:unconfigure can
# only restore the values it actually applied. A key somebody changed afterwards
# must be left alone instead of being silently reverted.
class AgileDemoSettingSnapshotTest < ActiveSupport::TestCase

  def setup
    @previous = { 'pbi_tracker_ids' => ['1'], 'task_status_ids' => ['2'] }
    @applied = { 'story_points_custom_field_id' => 7,
                 'pbi_tracker_ids' => [3],
                 'task_tracker_ids' => [4],
                 'task_status_ids' => [5, 6],
                 'pbi_status_ids' => [5, 6] }
  end

  def test_restore_puts_applied_keys_back
    current = @applied.merge('unrelated_setting' => 'keep me')
    restored, kept = AgileDemoSettingSnapshot.plan_restore(current, @previous, @applied)

    assert_equal ['1'], restored['pbi_tracker_ids']
    assert_equal ['2'], restored['task_status_ids']
    assert_equal 'keep me', restored['unrelated_setting']
    assert_equal [], kept
  end

  def test_keys_absent_before_are_removed_again
    current = @applied.dup
    restored, _kept = AgileDemoSettingSnapshot.plan_restore(current, @previous, @applied)

    assert_not restored.key?('story_points_custom_field_id')
    assert_not restored.key?('pbi_status_ids')
    assert restored.key?('pbi_tracker_ids')
  end

  def test_keys_changed_after_the_demo_are_kept
    current = @applied.merge('pbi_tracker_ids' => [9], 'pbi_status_ids' => [8])
    restored, kept = AgileDemoSettingSnapshot.plan_restore(current, @previous, @applied)

    assert_equal [9], restored['pbi_tracker_ids']
    assert_equal [8], restored['pbi_status_ids']
    assert_equal %w[pbi_tracker_ids pbi_status_ids], kept.sort
  end

  def test_string_ids_from_the_settings_store_compare_equal
    current = { 'task_tracker_ids' => %w[4] }
    restored, kept = AgileDemoSettingSnapshot.plan_restore(current, {}, @applied)

    assert_equal [], kept
    assert_not restored.key?('task_tracker_ids')
  end
end
