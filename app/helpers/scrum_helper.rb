# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module ScrumHelper

  # Board column badge: the card count, and the limit when one is configured.
  # Kept server side so the first render matches what the JS recomputes.
  def scrum_wip_badge(count, limit)
    limit = limit.to_i
    return count.to_s unless limit.positive?

    count > limit ? "#{count} #{l(:label_scrum_wip_of)} #{limit}!" : "#{count} / #{limit}"
  end

  include ProjectsHelper

  CFD_COLORS = ['#3b82f6', '#f59e0b', '#10b981', '#8b5cf6', '#64748b', '#ef4444', '#06b6d4', '#a855f7'].freeze

  CHART_WIDTH = 640
  CHART_HEIGHT = 240
  CHART_PAD_LEFT = 44
  CHART_PAD_RIGHT = 12
  CHART_PAD_TOP = 12
  CHART_PAD_BOTTOM = 26

  # Renders a multi-series line chart as inline SVG. No JS, no external library.
  # series: [{:name => String, :color => "#rrggbb", :values => [[label, value], ...]}]
  # options[:bands]: [{:from => value, :to => value, :color => "#rrggbb"}] shaded
  # horizontal reference bands drawn behind the series, such as p50-p85.
  def scrum_line_chart(series, options = {})
    labels = series.first ? series.first[:values].map { |point| point[0] } : []
    bands = options[:bands] || []
    band_values = bands.flat_map { |band| [band[:from].to_f, band[:to].to_f] }
    max = (series.map { |s| s[:values].map { |point| point[1].to_f }.max } + band_values).compact.max || 0.0
    max = 1.0 if max <= 0.0
    plot_width = CHART_WIDTH - CHART_PAD_LEFT - CHART_PAD_RIGHT
    plot_height = CHART_HEIGHT - CHART_PAD_TOP - CHART_PAD_BOTTOM
    count = labels.size
    x_for = lambda do |index|
      CHART_PAD_LEFT + (count <= 1 ? plot_width / 2.0 : (plot_width * index / (count - 1.0)))
    end
    y_for = lambda do |value|
      CHART_PAD_TOP + plot_height - (plot_height * (value.to_f / max))
    end

    svg = +''
    svg << %(<svg viewBox="0 0 #{CHART_WIDTH} #{CHART_HEIGHT}" class="scrum-chart" role="img">)
    bands.each do |band|
      top = y_for.call([band[:from].to_f, band[:to].to_f].max)
      bottom = y_for.call([band[:from].to_f, band[:to].to_f].min)
      svg << %(<rect x="#{CHART_PAD_LEFT}" y="#{top.round(1)}" width="#{plot_width}" height="#{(bottom - top).round(1)}" fill="#{band[:color] || '#fef3c7'}" opacity="0.4"/>)
    end
    [0.0, 0.5, 1.0].each do |fraction|
      value = max * fraction
      y = y_for.call(value)
      svg << %(<line x1="#{CHART_PAD_LEFT}" y1="#{y.round(1)}" x2="#{CHART_WIDTH - CHART_PAD_RIGHT}" y2="#{y.round(1)}" stroke="#e2e8f0"/>)
      svg << %(<text x="#{CHART_PAD_LEFT - 6}" y="#{(y + 4).round(1)}" text-anchor="end" font-size="10" fill="#64748b">#{value.round(1)}</text>)
    end
    series.each do |serie|
      points = serie[:values].each_with_index.map { |point, index| "#{x_for.call(index).round(1)},#{y_for.call(point[1]).round(1)}" }.join(' ')
      svg << %(<polyline fill="none" stroke="#{serie[:color]}" stroke-width="2" points="#{points}"/>)
      serie[:values].each_with_index do |point, index|
        svg << %(<circle cx="#{x_for.call(index).round(1)}" cy="#{y_for.call(point[1]).round(1)}" r="2.5" fill="#{serie[:color]}"><title>#{h(serie[:name])} #{h(point[0].to_s)}: #{point[1]}</title></circle>)
      end
    end
    step = (count / 8) + 1
    labels.each_with_index do |label, index|
      next unless count <= 12 || index % step == 0
      svg << %(<text x="#{x_for.call(index).round(1)}" y="#{CHART_HEIGHT - 8}" text-anchor="middle" font-size="10" fill="#64748b">#{h(label.to_s)}</text>)
    end
    svg << '</svg>'
    svg.html_safe
  end

  # Horizontal-free column chart as inline SVG: values [[label, value], ...].
  # Used for per-member pairing minutes and build-state counts; no JS, no library.
  # options[:colors] overrides the colour per bar.
  def scrum_column_chart(values, options = {})
    return ''.html_safe if values.empty?

    colors = options[:colors] || []
    labels = values.map { |point| point[0].to_s }
    numbers = values.map { |point| point[1].to_f }
    max = numbers.max.to_f
    max = 1.0 if max <= 0.0
    plot_width = CHART_WIDTH - CHART_PAD_LEFT - CHART_PAD_RIGHT
    plot_height = CHART_HEIGHT - CHART_PAD_TOP - CHART_PAD_BOTTOM
    column_width = plot_width.to_f / values.size

    svg = +''
    svg << %(<svg viewBox="0 0 #{CHART_WIDTH} #{CHART_HEIGHT}" class="scrum-chart" role="img">)
    [0.0, 0.5, 1.0].each do |fraction|
      value = max * fraction
      y = CHART_PAD_TOP + plot_height - (plot_height * fraction)
      svg << %(<line x1="#{CHART_PAD_LEFT}" y1="#{y.round(1)}" x2="#{CHART_WIDTH - CHART_PAD_RIGHT}" y2="#{y.round(1)}" stroke="#e2e8f0"/>)
      svg << %(<text x="#{CHART_PAD_LEFT - 6}" y="#{(y + 4).round(1)}" text-anchor="end" font-size="10" fill="#64748b">#{value.round(1)}</text>)
    end
    values.each_index do |index|
      number = numbers[index]
      bar_height = plot_height * (number / max)
      x = CHART_PAD_LEFT + (column_width * index)
      y = CHART_PAD_TOP + plot_height - bar_height
      color = if colors.empty?
                CFD_COLORS[index % CFD_COLORS.size]
              else
                colors[index % colors.size]
              end
      svg << %(<rect x="#{(x + 0.5).round(1)}" y="#{y.round(1)}" width="#{[column_width - 1.0, 1.0].max.round(1)}" height="#{bar_height.round(1)}" fill="#{color}"><title>#{h(labels[index])}: #{number.round(1)}</title></rect>)
      label_x = (x + (column_width / 2.0)).round(1)
      svg << %(<text x="#{label_x}" y="#{CHART_HEIGHT - 8}" text-anchor="middle" font-size="10" fill="#64748b">#{h(labels[index])}</text>)
    end
    svg << '</svg>'
    svg.html_safe
  end

  # Renders one stacked column per day. cfd: {:days => [{:date, :counts}], :status_ids => [...]}
  def scrum_stacked_day_chart(cfd, options = {})
    days = cfd[:days]
    status_ids = cfd[:status_ids]
    statuses = options[:statuses] || {}
    return ''.html_safe if days.empty?
    plot_width = CHART_WIDTH - CHART_PAD_LEFT - CHART_PAD_RIGHT
    plot_height = CHART_HEIGHT - CHART_PAD_TOP - CHART_PAD_BOTTOM
    totals = days.map { |day| day[:counts].values.sum }
    max = totals.max.to_f
    max = 1.0 if max <= 0.0
    column_width = plot_width.to_f / days.size

    svg = +''
    svg << %(<svg viewBox="0 0 #{CHART_WIDTH} #{CHART_HEIGHT}" class="scrum-chart" role="img">)
    days.each_with_index do |day, index|
      x = CHART_PAD_LEFT + (column_width * index)
      y = CHART_PAD_TOP + plot_height
      status_ids.each_with_index do |status_id, color_index|
        count = day[:counts][status_id].to_f
        next if count <= 0.0
        height = plot_height * (count / max)
        y -= height
        status = statuses[status_id]
        name = status ? status.name : "##{status_id}"
        color = CFD_COLORS[color_index % CFD_COLORS.size]
        svg << %(<rect x="#{(x + 0.5).round(1)}" y="#{y.round(1)}" width="#{[column_width - 1.0, 1.0].max.round(1)}" height="#{height.round(1)}" fill="#{color}"><title>#{h(name)} #{h(day[:date].to_s)}: #{count.to_i}</title></rect>)
      end
    end
    svg << %(<line x1="#{CHART_PAD_LEFT}" y1="#{CHART_PAD_TOP + plot_height}" x2="#{CHART_WIDTH - CHART_PAD_RIGHT}" y2="#{CHART_PAD_TOP + plot_height}" stroke="#cbd5e1"/>)
    step = (days.size / 8) + 1
    days.each_with_index do |day, index|
      next unless days.size <= 12 || (index % step).zero?
      label_x = (CHART_PAD_LEFT + (column_width * (index + 0.5))).round(1)
      label_y = CHART_HEIGHT - 8
      svg << %(<text x="#{label_x}" y="#{label_y}" text-anchor="middle" font-size="10" fill="#64748b">#{h(day[:date].strftime('%d/%m'))}</text>)
    end
    svg << '</svg>'
    svg.html_safe
  end

  def render_pbi_left_header(pbi)
    parts = []
    if Scrum::Setting.render_position_on_pbi
      parts << "#{l(:field_position)}: #{pbi.position}"
    end
    if Scrum::Setting.render_category_on_pbi and pbi.category
      parts << "#{l(:field_category)}: #{h(pbi.category.name)}"
    end
    if Scrum::Setting.render_version_on_pbi and pbi.fixed_version
      parts << "#{l(:field_fixed_version)}: #{link_to_version(pbi.fixed_version)}"
    end
    render :inline => parts.join(", ")
  end

  def render_pbi_right_header(pbi)
    parts = []
    if Scrum::Setting.render_author_on_pbi
      parts << authoring(pbi.created_on, pbi.author)
    end
    if Scrum::Setting.render_assigned_to_on_pbi and pbi.assigned_to
   #   parts << "#{l(:field_assigned_to)}: #{link_to_user(pbi.assigned_to)}"
       parts << "#{l(:field_assigned_to)}: #{link_to_user(pbi.assigned_to, :class => 'assignee')}"
    end
    if Scrum::Setting.render_updated_on_pbi and pbi.created_on != pbi.updated_on
      parts << "#{l(:label_updated_time, time_tag(pbi.updated_on))}"
    end
    render :inline => parts.join(", ")
  end

  def render_issue_icons(issue)
    icons = []
    if (User.current.allowed_to?(:view_time_entries, issue.project) and
        ((issue.is_pbi? and Scrum::Setting.render_pbis_speed) or
         (issue.is_task? and Scrum::Setting.render_tasks_speed)) and
        (speed = issue.speed))
      if speed <= Scrum::Setting.lowest_speed
        icons << render_issue_speed_icon(LOWEST_SPEED_ICON, speed)
      elsif speed <= Scrum::Setting.low_speed
        icons << render_issue_speed_icon(LOW_SPEED_ICON, speed)
      elsif speed >= Scrum::Setting.high_speed
        icons << render_issue_speed_icon(HIGH_SPEED_ICON, speed)
      end
    end
    icons << render_issue_icon(BLOCKED_ICON, l(:label_blocked)) if issue.scrum_blocked?
    render :inline => icons.compact.join(' ')
  end

  # One query for the whole subtree instead of one query per child project. Depth
  # comes from the parent chain already in memory; ordering by lft guarantees a
  # parent is seen before its children.
  def project_selector_tree(project)
    rows = project.self_and_descendants.visible.order(:lft).to_a
    depths = {}
    rows.each do |row|
      parent_depth = row.parent_id ? depths[row.parent_id] : nil
      depths[row.id] = parent_depth ? parent_depth + 1 : 0
    end
    rows.map { |row| ["#{'» ' * depths[row.id]}#{row.name}", row.id] }
  end

  DEVIATION_ICONS = [LOWEST_SPEED_ICON = "icon-major-deviation",
                     LOW_SPEED_ICON = "icon-minor-deviation",
                     HIGH_SPEED_ICON = "icon-below-deviation"]
  BLOCKED_ICON = "icon-blocked"

private

def render_issue_icon(icon, title = nil)
  link_to("", "#", :class => "icon float-icon #{icon}", :title => title)
end

def render_issue_speed_icon(icon, speed)
  render_issue_icon(icon, l(:label_issue_speed, :speed => speed))
end

end
