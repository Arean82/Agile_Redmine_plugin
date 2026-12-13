# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class EnableAgileGanttModule < ActiveRecord::Migration[6.1]
  # Before 1.1.0 the Agile Gantt shared Redmine's core +gantt+ module. Preserve
  # that visibility for projects that already had Gantt enabled; afterwards the
  # module is toggled independently.
  def up
    project_ids = select_values("SELECT project_id FROM enabled_modules WHERE name = 'gantt'")
    project_ids.each do |project_id|
      next if select_value("SELECT 1 FROM enabled_modules WHERE project_id = #{project_id.to_i} AND name = 'agile_gantt'")
      execute("INSERT INTO enabled_modules (project_id, name) VALUES (#{project_id.to_i}, 'agile_gantt')")
    end
  end

  def down
    execute("DELETE FROM enabled_modules WHERE name = 'agile_gantt'")
  end
end
