# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  class Setting

    def self.gantt_holiday_dates
      value = setting_or_default(:gantt_holiday_dates)
      return [] if value.nil?
      return value if value.is_a?(Array)

      value.to_s.split(',').map(&:strip).reject(&:empty?)
    end

    # Kanban column policy: the agreement printed on a column header. Stored per
    # status id so it survives renaming the status.
    def self.column_policy_for(status_id)
      policies = setting_or_default(:column_policies)
      return nil unless policies.is_a?(Hash)

      value = (policies[status_id.to_s] || policies[status_id.to_i]).to_s.strip
      value.presence
    end

    # Class of service is read from a configurable issue custom field so nothing
    # is hard-coded and an installation can use its own vocabulary.
    def self.class_of_service_custom_field_id
      value = setting_or_default(:class_of_service_custom_field_id).to_i
      value.positive? ? value : nil
    end

    # `warn` keeps the historical behaviour (warning only); `block` refuses the move.
    def self.wip_limit_blocks?
      wip_limit_policy.to_s == 'block'
    end

    def self.wip_limit_for(status_id)
      limits = setting_or_default(:wip_limits)
      if limits.is_a?(Hash)
        val = (limits[status_id.to_s] || limits[status_id.to_i]).to_i
        return val if val > 0
      end
      global = wip_limit
      global > 0 ? global : nil
    end

    %w(auto_update_pbi_status
       check_dependencies_on_pbi_sorting
       clear_new_tasks_assignee
       create_journal_on_pbi_position_change
       inherit_pbi_attributes
       pbi_is_closed_if_tasks_are_closed
       random_posit_rotation
       render_author_on_pbi
       render_category_on_pbi
       render_pbis_speed
       render_plugin_tips
       render_position_on_pbi
       render_tasks_speed
       render_updated_on_pbi
       render_version_on_pbi
       render_assigned_to_on_pbi
       show_project_totals_on_sprint
       show_project_totals_on_backlog
       sprint_burndown_day_zero
       use_remaining_story_points
       default_sprint_shared
       dod_enforce
       show_scope_creep
       blocker_escalation_email
       enable_global_agile
       enable_global_board
       ci_gate_closing
       allow_sprint_overlap
       project_progress_include_subtasks
       project_progress_show_in_sidebar
       auto_create_next_sprint
       mcp_enabled).each do |setting|
      src = <<-END_SRC
    def self.#{setting}
        setting_or_default_boolean(:#{setting})
      end
    def self.#{setting}?
        setting_or_default_boolean(:#{setting})
      end
      END_SRC
      class_eval src, __FILE__, __LINE__
    end

    %w(doer_color
       reviewer_color
       default_sprint_name
       postit_size
       spillover_mode
       spillover_target
       notify_on_sprint_completed
       monthly_report_enabled
       monthly_report_receivers
       webhook_url
       max_report_deliveries
       scheduler_interval_seconds
       webhook_secret
       ci_token
       wip_limit_policy
       sprint_overdue_action
       project_progress_method).each do |setting|
      src = <<-END_SRC
    def self.#{setting}
        setting_or_default(:#{setting})
      end
      END_SRC
      class_eval src, __FILE__, __LINE__
    end

    %w(pbi_status_ids
       pbi_tracker_ids
       spike_tracker_ids
       refactor_tracker_ids
       task_status_ids
       task_tracker_ids
       verification_activity_ids).each do |setting|
      src = <<-END_SRC
    def self.#{setting}
        collect_ids(:#{setting})
      end
      END_SRC
      class_eval src, __FILE__, __LINE__
    end

    %w(blocked_custom_field_id
       closed_pbi_status_id
       simple_pbi_custom_field_id
       story_points_custom_field_id
       doer_reviewer_postit_user_field_id).each do |setting|
      src = <<-END_SRC
    def self.#{setting}
        ::Setting.plugin_Agile_Redmine_plugin[:#{setting}.to_s]
      end
      END_SRC
      class_eval src, __FILE__, __LINE__
    end

    module TrackerFields
      FIELDS = 'fields'
      CUSTOM_FIELDS = 'custom_fields'
      SPRINT_BOARD_FIELDS = 'sprint_board_fields'
      SPRINT_BOARD_CUSTOM_FIELDS = 'sprint_board_custom_fields'
    end

  def self.tracker_fields(tracker, type = TrackerFields::FIELDS)
      collect("tracker_#{tracker}_#{type}")
    end

  def self.tracker_field?(tracker, field, type = TrackerFields::FIELDS)
      tracker_fields(tracker, type).include?(field.to_s)
    end

  def self.sprint_board_fields
      [:status_id, :category_id, :fixed_version_id]
    end

  def self.task_tracker
      Tracker.all(task_tracker_ids)
    end

  def self.tracker_id_color(id)
      setting_or_default("tracker_#{id}_color")
    end

  def self.board_poll_interval_seconds
      setting_or_default_integer(:board_poll_interval_seconds, :min => 0, :max => 3600)
  end

  def self.sprint_due_reminder_days
      setting_or_default_integer(:sprint_due_reminder_days, :min => 0, :max => 60)
  end

  def self.product_burndown_sprints
      setting_or_default_integer(:product_burndown_sprints, :min => 0)
    end

  def self.product_burndown_extra_sprints
      setting_or_default_integer(:product_burndown_extra_sprints, :min => 0)
    end

  def self.lowest_speed
      setting_or_default_integer(:lowest_speed, :min => 0, :max => 99)
    end

  def self.low_speed
      setting_or_default_integer(:low_speed, :min => 0, :max => 99)
    end

  def self.high_speed
      setting_or_default_integer(:high_speed, :min => 101, :max => 10000)
    end

  def self.wip_limit
      setting_or_default_integer(:wip_limit, :min => 1, :max => 100)
    end

  def self.blocker_escalation_days
    setting_or_default_integer(:blocker_escalation_days, :min => 0, :max => 365)
  end

  def self.agile_menu_location
    value = setting_or_default(:agile_menu_location).to_s
    %w(top_menu account_menu admin_menu none).include?(value) ? value : 'top_menu'
  end

  def self.agile_menu_caption
    setting_or_default(:agile_menu_caption).to_s
  end

  def self.default_sprint_days
      setting_or_default_integer(:default_sprint_days, :min => 1, :max => 20)
    end

  def self.setting_or_default(setting)
      ::Setting.plugin_Agile_Redmine_plugin[setting.to_s] || Redmine::Plugin::registered_plugins[:Agile_Redmine_plugin].settings[:default][setting]
    end

  # The MCP token is stored encrypted: the settings form posts it in clear text
  # and the page shows it in clear text to the administrator, so it is encrypted
  # on the way in and decrypted on the way out. A value stored before encryption
  # existed is read as it is, so an upgrade keeps the token working.
  def self.mcp_token
    Scrum::Secret.decrypt(setting_or_default(:mcp_token).to_s)
  end

  # The MCP endpoint token is generated, never typed by hand: enabling the endpoint
  # with no token stored creates one and writes it, so the settings page and the
  # endpoint always carry the same secret.
  def self.ensure_mcp_token!
    token = mcp_token.to_s
    return token unless token.empty?

    token = generate_mcp_token
    write_mcp_token(token)
    token
  end

  # A token that reached the settings in clear text (typed, generated into the
  # form, or stored before encryption existed) is encrypted once, after the
  # settings form has saved. Nothing is written when the value is already ours.
  def self.protect_mcp_token!
    current = ::Setting.plugin_Agile_Redmine_plugin
    return unless current.is_a?(Hash)

    stored = current['mcp_token'].to_s
    return if stored.empty? || Scrum::Secret.encrypted?(stored)

    write_mcp_token(stored)
  end

  def self.write_mcp_token(token)
    current = ::Setting.plugin_Agile_Redmine_plugin || {}
    ::Setting.plugin_Agile_Redmine_plugin = current.merge('mcp_token' => Scrum::Secret.encrypt(token))
  end

  # A fresh token without writing it: the settings page fills the token field with
  # it and the form's own save stores it, so one generator serves both paths.
  def self.generate_mcp_token
    SecureRandom.hex(24)
  end

  def self.setting_or_default_boolean(setting)
      setting_or_default(setting) == '1'
    end

  def self.setting_or_default_integer(setting, options = {})
      value = setting_or_default(setting).to_i
      value = options[:min] if options[:min] and value < options[:min]
      value = options[:max] if options[:max] and value > options[:max]
      value
    end

  def self.collect_ids(setting)
    (::Setting.plugin_Agile_Redmine_plugin[setting.to_s] || []).collect{|value| value.to_i}
  end

  def self.collect(setting)
    (::Setting.plugin_Agile_Redmine_plugin[setting.to_s] || [])
  end

end
end
