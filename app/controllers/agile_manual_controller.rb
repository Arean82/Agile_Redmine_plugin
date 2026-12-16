# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The plugin's user manual, rendered inside Redmine. The settings page shows the
# same HTML in a dialog (app/views/agile_manual/_dialog.html.erb); this page is
# what /agile/manual answers, so the manual also works without JavaScript.
class AgileManualController < ApplicationController
  before_action :require_login

  def show
    @html = Scrum::UserManual.html
    respond_to do |format|
      format.html
    end
  end
end
