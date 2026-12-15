# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require_dependency 'application_helper'

module Scrum
  module ApplicationHelperPatch
    def self.included(base)
      base.class_eval do

        def link_to_sprint(sprint, include_project_prefix = false)
          if sprint.is_product_backlog?
            path = product_backlog_path(sprint)
          else
            path = sprint
          end
          label = h(sprint.name)
          label = "#{sprint.project.name}:#{label}" if include_project_prefix
          return link_to(label, path)
        end

        def link_to_sprint_stats(sprint, include_project_prefix = false)
          if sprint.is_product_backlog?
            return nil
          else
            path = stats_sprint_path(sprint)
            label = l(:label_sprint_stats_name, :name => sprint.name)
            label = "#{sprint.project.name}:#{label}" if include_project_prefix
            return link_to(label, path)
          end
        end

        def link_to_sprint_burndown(sprint, include_project_prefix = false)
          if sprint.is_product_backlog?
            label = l(:label_burndown, :name => sprint.name)
            path = burndown_product_backlog_path(sprint)
          else
            label = l(:label_sprint_burndown_chart_name, :name => sprint.name)
            path = burndown_sprint_path(sprint)
          end
          label = "#{sprint.project.name}:#{label}" if include_project_prefix
          return link_to(label, path)
        end

        def link_to_release_plan(sprint, include_project_prefix = false)
          unless sprint.is_product_backlog?
            return nil
          end
          label = l(:label_release_plan_name, :name => sprint.name)
          label = "#{project.name}:#{label}" if include_project_prefix
          return link_to(label, release_plan_product_backlog_path(sprint))
        end

        alias_method :parse_redmine_links_without_scrum, :parse_redmine_links
        def parse_redmine_links(text, default_project, obj, attr, only_path, options)
          result = parse_redmine_links_without_scrum(text, default_project, obj, attr, only_path, options)
          text.gsub!(%r{([\s\(,\-\[\>]|^)(!)?(([a-z0-9\-_]+):)?(sprint|burndown|stats|product\-backlog|release\-plan)?((#)((\d*)|(current|latest)))(?=(?=[[:punct:]][^A-Za-z0-9_/])|,|\s|\]|<|$)}) do |_m|
            leading, project_identifier, element_type, separator, element_id_text = $1, $4, $5, $7, $8
            link = nil
            project = default_project
            if project_identifier
              project = Project.visible.find_by_identifier(project_identifier)
            end
            if project and element_type and element_id_text
              element_id = element_id_text.to_i
              include_project_prefix = (project != default_project)
              case element_type
                when 'sprint', 'burndown', 'stats', 'product-backlog', 'release-plan'
                  if ((element_id_text == 'latest') or (element_id_text == 'current'))
                    sprint = project.last_sprint
                  else
                    sprint = project.sprints_and_product_backlogs.find_by_id(element_id)
                  end
              end
              unless sprint.nil?
                case element_type
                  when 'sprint', 'product-backlog'
                    link = link_to_sprint(sprint, include_project_prefix)
                  when 'burndown'
                    link = link_to_sprint_burndown(sprint, include_project_prefix)
                  when 'stats'
                    link = link_to_sprint_stats(sprint, include_project_prefix)
                  when 'release-plan'
                    link = link_to_release_plan(sprint, include_project_prefix)
                end
              end
            end
            (leading + (link || "#{project_identifier}#{element_type}#{separator}#{element_id_text}"))
          end
          return result
        end

        def scrum_tips
          tips = []
          if Scrum::Setting.render_plugin_tips and User.current.logged?
            back_url = url_for(params.permit!)
            if User.current.admin?
              # Plugin permissions check.
              unless @project and !(@project.module_enabled?(:scrum))
                scrum_permissions = Redmine::AccessControl.modules_permissions(['scrum']).select{|p| p.project_module}.collect{|p| p.name}
                active_scrum_permissions = Role.all.collect{|r| r.permissions & scrum_permissions}.flatten
                if active_scrum_permissions.empty?
                  tips << l(:label_tip_no_permissions,
                            :link => link_to(l(:label_tip_permissions_link), permissions_roles_path))
                end
              end
              # Minimal plugin settings check.
              plugin_settings_link = link_to(l(:label_tip_plugin_settings_link),
                                            plugin_settings_path(:id => :Agile_Redmine_plugin))
              if Scrum::Setting.story_points_custom_field_id.blank?
                tips << l(:label_tip_no_plugin_setting, :link => plugin_settings_link,
                          :setting => l(:label_setting_story_points_custom_field))
              end
              if Scrum::Setting.pbi_tracker_ids.empty?
                tips << l(:label_tip_no_plugin_setting, :link => plugin_settings_link,
                          :setting => l(:label_pbi_plural))
              end
              if Scrum::Setting.task_tracker_ids.empty?
                tips << l(:label_tip_no_plugin_setting, :link => plugin_settings_link,
                          :setting => l(:label_task_plural))
              end
              if Scrum::Setting.task_status_ids.empty?
                tips << l(:label_tip_no_plugin_setting, :link => plugin_settings_link,
                          :setting => l(:label_setting_task_statuses))
              end
              if Scrum::Setting.pbi_status_ids.empty?
                tips << l(:label_tip_no_plugin_setting, :link => plugin_settings_link,
                          :setting => l(:label_setting_pbi_statuses))
              end
            end
            # Project configuration checks.
            if @project and @project.persisted? and @project.module_enabled?(:scrum)
              product_backlog_link = link_to(l(:label_tip_product_backlog_link),
                                             project_product_backlog_index_path(@project))
              # At least one PB check.
              if @project.product_backlogs.empty?
                tips << l(:label_tip_no_product_backlogs,
                          :link => link_to(l(:label_tip_new_product_backlog_link),
                                           new_project_sprint_path(@project, :create_product_backlog => true,
                                                                   :back_url => back_url)))
              end
              # At least one Sprint check.
              if @project.sprints.empty?
                tips << l(:label_tip_no_sprints,
                          :link => link_to(l(:label_tip_new_sprint_link),
                                           new_project_sprint_path(@project, :back_url => back_url)))
              end
              # Product backlog (+release plan) checks.
              if @product_backlog and @product_backlog.persisted?
                # No PBIs check.
                if @product_backlog.pbis.empty?
                  tips << l(:label_tip_product_backlog_without_pbis, :link => product_backlog_link)
                end
                # Release plan checks.
                if params[:controller] == 'scrum' and params[:action] == 'release_plan'
                  # No versions check.
                  if @project.versions.empty?
                    tips << l(:label_tip_project_without_versions,
                              :link => link_to(l(:label_tip_new_version_link),
                                               new_project_version_path(@project, :back_url => back_url)))
                  end
                end
              end
              # Sprint checks.
              if @sprint and @sprint.persisted? and !(@sprint.is_product_backlog?)
                sprint_board_link = link_to(l(:label_tip_sprint_board_link),
                                            sprint_path(@sprint))
                there_are_simple_pbis = false
                there_are_only_simple_pbis = true
                @sprint.pbis.each do |pbi|
                  if pbi.is_simple_pbi?
                    there_are_simple_pbis = true
                  else
                    there_are_only_simple_pbis = false
                  end
                end
                # No PBIs check.
                if @sprint.pbis.empty?
                  tips << l(:label_tip_sprint_without_pbis, :sprint_board_link => sprint_board_link,
                            :product_backlog_link => product_backlog_link)
                end
                # No tasks check.
                if @sprint.tasks.empty? and not there_are_simple_pbis
                  tips << l(:label_tip_sprint_without_tasks, :link => sprint_board_link)
                end
                # Orphan tasks check.
                if (orphan_tasks = @sprint.orphan_tasks).any?
                  issues_link = orphan_tasks.collect{ |task|
                    link_to_issue(task, :subject => false, :tracker => false)
                  }.join(', ')
                  tips << l(:label_tip_sprint_with_orphan_tasks, :link => issues_link)
                end
                # No estimated effort check.
                if @sprint.efforts.empty? and not there_are_only_simple_pbis
                  tips << l(:label_tip_sprint_without_efforts,
                            :link => link_to(l(:label_tip_sprint_effort_link),
                                             edit_effort_sprint_path(@sprint, :back_url => back_url)))
                end
                # No project members on edit Sprint effort view.
                if @project.members.empty? and params[:action].to_s == 'edit_effort'
                  tips << l(:label_tip_project_without_members,
                            :link => link_to(l(:label_tip_project_members_link),
                                             settings_project_path(@project, :tab => :members)))
                end
              end
            end
          end
          return tips
        end

        def render_time(time, unit, options = {})
          if time.nil?
            ''
          else
            if time.is_a?(Integer)
              text = ("%d" % time) unless options[:ignore_zero] and time == 0
            elsif time.is_a?(Float)
              text = ("%g" % time) unless options[:ignore_zero] and time == 0.0
            else
              text = time unless options[:ignore_zero] and (time.blank? or (time == '0'))
            end
            unless text.blank?
              text = "#{text}#{options[:space_unit] ? ' ' : ''}#{unit}"
              unless options[:link].nil?
                text = link_to(text, options[:link])
              end
              render :inline => "<span title=\"#{options[:title]}\">#{text}</span>"
            end
          end
        end

        def render_hours(hours, options = {})
          render_time(hours, 'h', options)
        end

        def render_sps(sps, options = {})
          render_time(sps, l(:label_story_point_unit), options)
        end

        # ---- XP artefacts on cards and in the issue sidebar -------------------

        def agile_work_type_badge(issue)
          if issue.is_spike?
            content_tag(:span, l(:label_work_type_spike), :class => 'scrum-xp-badge scrum-xp-spike',
                        :title => l(:label_work_type_spike_hint))
          elsif issue.is_refactor?
            content_tag(:span, l(:label_work_type_refactor), :class => 'scrum-xp-badge scrum-xp-refactor',
                        :title => l(:label_work_type_refactor_hint))
          end
        end

        def ci_state_badge(status)
          state = status.state.to_s
          title = l(:text_ci_badge_title, :state => l("label_ci_status_#{state}"),
                  :time => format_time(status.reported_at))
          content_tag(:span, l("label_ci_status_#{state}"), :class => "scrum-ci-badge scrum-ci-#{state}",
                      :title => title)
        end

        def agile_ci_badge(issue)
          return nil unless AgileMethodologyProfile.practice?(issue.project, :ci_status)

          status = AgileCiStatus.latest_for(issue.id)
          status && ci_state_badge(status)
        end

        def agile_pairing_badge(issue)
          return nil unless AgileMethodologyProfile.practice?(issue.project, :pairing)

          session = issue.agile_pair_sessions.active.first
          return nil if session.nil?

          content_tag(:span, l(:label_pairing_active), :class => 'scrum-xp-badge scrum-xp-pair',
                      :title => l(:text_pairing_active_title,
                                  :driver => session.driver&.name.to_s,
                                  :navigator => session.navigator&.name.to_s))
        end

        def agile_age_chip(issue)
          return nil unless ::AgileMethodologyProfile.practice?(issue.project, :wip_age)

          days = issue.days_in_status
          content_tag(:span, l(:label_age_in_status, :days => days),
                      :class => 'scrum-xp-badge scrum-age-badge',
                      :title => l(:label_age_in_status_hint))
        end

        # A card shortcut to the pairing form on the issue page, for an issue that
        # is not paired right now.
        def agile_pair_link(issue)
          return nil unless ::AgileMethodologyProfile.practice?(issue.project, :pairing)
          return nil unless User.current.allowed_to?(:log_pair_session, issue.project)
          return nil if issue.closed?
          return nil if issue.agile_pair_sessions.active.exists?

          link_to(l(:label_pairing_start), issue_path(issue, :anchor => 'scrum-pairing'),
                  :class => 'scrum-xp-badge scrum-xp-pair-link',
                  :title => l(:label_pairing_start_hint))
        end

        def agile_blocked_chip(issue)
          return nil unless ::AgileMethodologyProfile.practice?(issue.project, :wip_age)
          return nil unless issue.scrum_blocked?

          content_tag(:span, l(:label_blocked_for, :days => issue.blocked_days),
                      :class => 'scrum-xp-badge scrum-blocked-badge',
                      :title => l(:label_blocked_for_hint))
        end

        # All chips for one issue, in a single span so a card can drop them in.
        def render_agile_badges(issue)
          badges = [agile_work_type_badge(issue), agile_ci_badge(issue), agile_pairing_badge(issue),
                    agile_pair_link(issue), agile_blocked_chip(issue), agile_age_chip(issue)].compact
          return ''.html_safe if badges.empty?

          content_tag(:span, safe_join(badges, ' '), :class => 'scrum-xp-badges')
        end

        # Days the issue spent in each status with its wait/work classification
        # taken from the project's first board. Empty until it has a journal.
        def agile_issue_status_spans(issue)
          classification = agile_stage_classification(issue.project)
          spans = []
          current = issue.status_id
          current_time = issue.created_on
          issue.journals.reorder(:created_on, :id).each do |journal|
            journal.details.each do |detail|
              next unless detail.property == 'attr' && detail.prop_key == 'status_id'
              next unless journal.created_on && detail.value

              spans << [current, current_time, journal.created_on] if current_time
              current = detail.value.to_i
              current_time = journal.created_on
            end
          end
          finish = issue.closed_on || Time.zone.now
          spans << [current, current_time, finish] if current_time && finish && finish > current_time
          rows = {}
          spans.each do |status_id, from, to|
            days = (to - from) / 86_400.0
            entry = (rows[status_id] ||= {:status_id => status_id, :days => 0.0,
                                          :waiting => classification[status_id] == 'waiting'})
            entry[:days] += days
          end
          rows.values.each { |row| row[:days] = row[:days].round(1) }
                .sort_by { |row| -row[:days] }
        end

        def agile_stage_classification(project)
          board = project.scrum_boards.sorted.first
          return {} if board.nil?

          board.ordered_columns.each_with_object({}) { |column, map| map[column.status_id] = column.stage_type }
        end

        # Which artefacts the current project's methodology enables. A project
        # without a profile has every practice, so nothing disappears by default.
        def agile_practice?(practice)
          ::AgileMethodologyProfile.practice?(@project, practice)
        end

        def render_scrum_help(unique_id = nil)
          template = nil
          case params[:controller].to_sym
          when :sprints
            case params[:action].to_sym
            when :show
              template = 'sprint/board'
            when :burndown
              template = (params[:type] and (params[:type] == 'sps')) ?
                         'sprint/burndown_sps' : 'sprint/burndown_effort'
            when :stats
              template = 'sprint/stats'
            when :new, :edit
              template = params[:create_product_backlog] ? 'product_backlog/form' : 'sprint/form'
            when :edit_effort
              template = 'sprint/edit_effort'
            end
          when :product_backlog
            case params[:action].to_sym
            when :show
              template = 'product_backlog/board'
            when :burndown
              template = 'product_backlog/burndown'
            when :release_plan
              template = 'product_backlog/release_plan'
            end
          when :scrum
            case params[:action].to_sym
            when :stats
              template = 'scrum/stats'
            end
          when :projects
            case params[:action].to_sym
            when :settings
              if unique_id == 'sprints'
                template = 'project_settings/sprints'
              elsif unique_id == 'dod'
                template = 'dod/items'
              elsif unique_id == 'dor'
                template = 'dor/items'
              elsif unique_id == 'methodology'
                template = 'project_settings/methodology'
              elsif unique_id == 'lean'
                template = 'lean/settings'
              elsif unique_id == 'product_backlogs'
                template = 'project_settings/product_backlogs'
              end
            end
          when :agile_lean
            case params[:action].to_sym
            when :index
              template = 'lean/dashboard'
            when :value_stream
              template = 'lean/value_stream'
            end
          when :agile_xp
            case params[:action].to_sym
            when :index
              template = 'xp/dashboard'
            when :ci_history
              template = 'xp/ci_history'
            end
          when :settings
            case params[:action].to_sym
            when :plugin
              case params[:id].to_s
              when 'Agile_Redmine_plugin'
                template = 'scrum/settings'
              end
            end
          end
          unless template.nil?
            links = {}
            links[:plugin_settings] = link_to(l(:label_tip_plugin_settings_link),
                                              plugin_settings_path(:id => :Agile_Redmine_plugin))
            links[:permissions] = link_to(l(:label_tip_permissions_link),
                                          permissions_roles_path)
            links[:sprint_effort] = link_to(l(:label_tip_sprint_effort_link),
                                            edit_effort_sprint_path(@sprint,
                                                                    :back_url => url_for(params.permit!))) if @sprint and not @sprint.new_record?
          end
          return template.nil? ? '' : render(:partial => 'help/help',
                                             :formats => [:html],
                                             :locals => {:template => template,
                                                         :unique_id => unique_id,
                                                         :links => links})
        end

      end
    end
  end
end
