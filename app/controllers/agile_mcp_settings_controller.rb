# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The MCP settings that cannot live inside Redmine's settings form: the XML
# download. Administrator-only, and it writes no setting.
class AgileMcpSettingsController < ApplicationController

  before_action :require_admin

  # Sends the saved settings as an XML file. The token inside is the credential;
  # without one there is nothing for a client to authenticate with.
  def export
    if Scrum::Setting.mcp_token.blank?
      flash[:error] = l(:text_agile_mcp_export_no_token)
      redirect_to plugin_settings_path(:id => 'Agile_Redmine_plugin')
      return
    end

    xml = Scrum::McpSettingsXml.render(
      :endpoint => "#{request.base_url}#{agile_mcp_path}",
      :enabled => Scrum::Setting.mcp_enabled?,
      :token => Scrum::Setting.mcp_token
    )
    # The file carries the token, so no shared cache may keep a copy.
    response.headers['Cache-Control'] = 'no-store'
    send_data xml, :filename => 'agile_mcp_settings.xml',
                   :type => 'application/xml; charset=utf-8'
  end

end
