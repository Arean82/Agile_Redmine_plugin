# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The plugin's user manual, rendered inside Redmine so the settings page can
# open it in a popup instead of linking to a file on the server.
class AgileManualController < ApplicationController
  before_action :require_login

  MANUAL_PATH = File.expand_path('../../USER_MANUAL.md', __dir__).freeze

  def show
    @html = Redmine::WikiFormatting.to_html(Setting.text_formatting, File.read(MANUAL_PATH, encoding: 'utf-8')).html_safe
    respond_to do |format|
      format.html
    end
  end
end
