# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require 'net/http'
require 'uri'
require 'ipaddr'

module Scrum
  # Posts sprint lifecycle events to a webhook without blocking the request
  # for longer than the configured timeout, and without hiding failures.
  class WebhookNotifier

    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5

    def self.notify(url, payload)
      uri = URI.parse(url)
      unless ['http', 'https'].include?(uri.scheme)
        Rails.logger.warn("Scrum webhook ignored: unsupported scheme #{uri.scheme.inspect}")
        return false
      end
      if private_address?(uri.host)
        Rails.logger.warn("Scrum webhook ignored: private address #{uri.host.inspect}")
        return false
      end
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == 'https')
      http.open_timeout = OPEN_TIMEOUT
      http.read_timeout = READ_TIMEOUT
      request = Net::HTTP::Post.new(uri.request_uri)
      request['Content-Type'] = 'application/json'
      request.body = payload.to_json
      response = http.request(request)
      Rails.logger.info("Scrum webhook delivered: #{response.code}")
      true
    rescue StandardError => e
      Rails.logger.error("Scrum webhook failed: #{e.class}: #{e.message}")
      false
    end

    def self.private_address?(host)
      return true if host.nil?
      return true if host == 'localhost'
      address = IPAddr.new(host) rescue nil
      return false if address.nil?
      address.loopback? || address.private? || address.link_local?
    end

  end
end
