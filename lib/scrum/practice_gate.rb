# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Server-side half of the methodology profile. Hiding a menu entry is only the
  # visible side: a practice the profile does not enable must also refuse the
  # request, or a Lean project could still open /sprints by URL and the JSON API
  # would answer for a methodology that does not use it.
  module PracticeGate
    private

    # Returns true when the project runs the practice (or has no profile at all),
    # otherwise renders 403 and halts the filter chain.
    def require_practice(practice)
      return true if @project.nil?
      return true if ::AgileMethodologyProfile.practice?(@project, practice)

      render_403
      false
    end

    def require_sprints_practice
      require_practice(:sprints)
    end

    def require_backlog_practice
      require_practice(:backlog)
    end

    def require_boards_practice
      require_practice(:boards)
    end

    def require_flow_metrics_practice
      require_practice(:flow_metrics)
    end

    def require_pairing_practice
      require_practice(:pairing)
    end

    def require_ci_status_practice
      require_practice(:ci_status)
    end

    # For controllers that resolve an issue instead of the project (the inbound
    # build endpoint has no project context before the issue is found).
    def practice_enabled?(project, practice)
      return true if project.nil?

      ::AgileMethodologyProfile.practice?(project, practice)
    end
  end
end
