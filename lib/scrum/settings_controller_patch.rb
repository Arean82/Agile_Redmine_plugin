# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # When the MCP endpoint is switched on with no token yet, a token is generated at
  # the moment the settings are saved. The administrator never has to invent one.
  # The token reaches the form in clear text, so the saved value is encrypted here.
  module SettingsControllerPatch
    def self.included(base)
      base.prepend(self)
    end

    def plugin
      super
      return unless request.post? && params[:id].to_s == 'Agile_Redmine_plugin'

      Scrum::Setting.protect_mcp_token!
      return unless Scrum::Setting.mcp_enabled?

      Scrum::Setting.ensure_mcp_token!
    end
  end
end
