# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require 'cgi'

module Scrum
  # The plugin's MCP endpoint settings as an XML document, so the address, the
  # tool list and the token can be handed to an AI client or another plugin
  # instead of retyping three fields. The token is written in clear text on
  # purpose: the file is the credential and has to carry it.
  module McpSettingsXml

    ROOT = 'agile-mcp'.freeze
    VERSION = '1'.freeze

    def self.render(endpoint:, enabled:, token:)
      lines = []
      lines << '<?xml version="1.0" encoding="UTF-8"?>'
      lines << "<#{ROOT} version=\"#{VERSION}\">"
      lines << '  <server>'
      lines << "    <enabled>#{flag(enabled)}</enabled>"
      lines << "    <endpoint>#{escape(endpoint)}</endpoint>"
      lines << "    <tools>#{escape(tool_names.join(', '))}</tools>"
      lines << '  </server>'
      lines << '  <auth>'
      lines << "    <token>#{escape(token)}</token>"
      lines << '  </auth>'
      lines << "</#{ROOT}>"
      lines.join("\n") + "\n"
    end

    def self.tool_names
      Scrum::McpTools::TOOLS.keys
    end

    def self.flag(value)
      value ? '1' : '0'
    end

    def self.escape(value)
      CGI.escapeHTML(value.to_s)
    end

  end
end
