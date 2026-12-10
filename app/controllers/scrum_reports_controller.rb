# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Self-service opt-out, reachable from the account menu. The user owns the
# decision; the admin page only mirrors it.
class ScrumReportsController < ApplicationController

  before_action :require_login

  def show
    @opted_out = ScrumReportOptout.opted_out?(User.current)
    @optout = ScrumReportOptout.find_by(:user_id => User.current.id)
  end

  def update
    if params[:opted_out] == '1'
      ScrumReportOptout.opt_out!(User.current, params[:reason])
      flash[:notice] = l(:notice_you_opted_out)
    else
      ScrumReportOptout.opt_in!(User.current)
      flash[:notice] = l(:notice_you_opted_in)
    end
    redirect_to my_scrum_reports_path
  end

end
