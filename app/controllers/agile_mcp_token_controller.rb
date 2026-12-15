# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Answers the settings page's *Generate new token* button with a fresh MCP access
# token. The token is not stored here: the settings form carries it as
# settings[mcp_token], so the button never changes a setting behind the form's
# back and the administrator still clicks Apply to keep it.
class AgileMcpTokenController < ApplicationController

  before_action :require_admin

  def create
    render :json => { :token => Scrum::Setting.generate_mcp_token }
  end

end
