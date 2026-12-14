# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Program board: epics across the sprints that carry them, for planning above a
# single sprint. Global page, login only, every column filtered to what the user
# may see.
class AgileProgramController < ApplicationController
  # One page of epics is enough to plan against; the size is surfaced in the view
  # so a truncated board never looks like a complete one.
  EPIC_LIMIT = 100

  before_action :require_login
  accept_api_auth :index

  def index
    @projects = Project.visible.has_module(:scrum).sorted.to_a
    @sprints = Sprint.where(:project_id => @projects.map(&:id), :is_product_backlog => false)
                     .where.not(:status => 'closed')
                     .order(:sprint_start_date)
                     .select { |sprint| User.current.allowed_to?(:view_sprint_board, sprint.project) }
    epics = Issue.visible.where(:project_id => @projects.map(&:id), :parent_id => nil)
                 .where.not(:due_date => nil)
                 .includes(:project, :tracker)
                 .order(:due_date)
                 .limit(EPIC_LIMIT + 1)
                 .to_a
    @epics_truncated = epics.size > EPIC_LIMIT
    @epic_limit = EPIC_LIMIT
    @epics = @epics_truncated ? epics.first(EPIC_LIMIT) : epics
    @cells = program_cells

    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :sprints => @sprints.map { |sprint| { :id => sprint.id, :name => sprint.name,
                                                :project_id => sprint.project_id,
                                                :start_date => sprint.sprint_start_date,
                                                :end_date => sprint.sprint_end_date } },
          :epics => @epics.map { |epic| { :id => epic.id, :subject => epic.subject,
                                          :project_id => epic.project_id,
                                          :due_date => epic.due_date,
                                          :sprints => @cells[epic.id] || {} } }
        }
      }
    end
  end

  private

  # epic id => { sprint id => { total, closed } } so the grid shows progress per
  # cell rather than a bare count.
  def program_cells
    epic_by_root = @epics.index_by(&:id)
    cells = Hash.new { |hash, key| hash[key] = {} }
    Issue.visible.where(:root_id => epic_by_root.keys)
         .where.not(:sprint_id => nil)
         .includes(:status)
         .find_each do |issue|
      epic = epic_by_root[issue.root_id]
      next if epic.nil?

      cell = (cells[epic.id][issue.sprint_id] ||= { :total => 0, :closed => 0 })
      cell[:total] += 1
      cell[:closed] += 1 if issue.closed?
    end
    cells
  end
end
