# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require 'net/http'
require 'uri'
require 'ipaddr'
require 'resolv'
require 'openssl'

module Scrum
  # Posts sprint lifecycle events to a webhook. The host is resolved before the
  # request so a hostname pointing at the server's own network is refused just
  # like a literal private address.
  class WebhookNotifier

    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5

    # Loopback, link-local, private, carrier-grade NAT, multicast and reserved
    # ranges, for both address families.
    BLOCKED_RANGES = %w(
      0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16
      172.16.0.0/12 192.168.0.0/16 198.18.0.0/15 224.0.0.0/4 240.0.0.0/4
      ::/128 ::1/128 fc00::/7 fe80::/10 ff00::/8
    ).map { |range| IPAddr.new(range) }.freeze

    # Queues the delivery so the request is not held for the connect and read
    # timeouts. Falls back to an inline send when no queue adapter can enqueue.
    def self.notify_later(url, payload, event = nil)
      Scrum::WebhookDeliveryJob.perform_later(url, payload, event)
    rescue StandardError => e
      Rails.logger.warn("Scrum webhook could not be queued (#{e.class}: #{e.message}), sending inline")
      notify(url, payload, event)
    end

    def self.notify(url, payload, event = nil)
      uri = URI.parse(url)
      unless ['http', 'https'].include?(uri.scheme)
        Rails.logger.warn("Scrum webhook ignored: unsupported scheme #{uri.scheme.inspect}")
        ::ScrumWebhookDelivery.record!(url, event, false, nil, "unsupported scheme #{uri.scheme}", payload)
        return false
      end
      pinned = allowed_address(uri.host)
      if pinned.nil?
        Rails.logger.warn("Scrum webhook ignored: blocked address #{uri.host.inspect}")
        ::ScrumWebhookDelivery.record!(url, event, false, nil, "blocked address #{uri.host}", payload)
        return false
      end
      http = Net::HTTP.new(uri.host, uri.port)
      # Connect to the address that was checked, so a DNS answer that changes
      # between the check and the connection cannot redirect the request.
      http.ipaddr = pinned
      http.use_ssl = (uri.scheme == 'https')
      http.open_timeout = OPEN_TIMEOUT
      http.read_timeout = READ_TIMEOUT
      request = Net::HTTP::Post.new(uri.request_uri)
      request['Content-Type'] = 'application/json'
      body = payload.to_json
      signature = signature_for(body)
      request['X-Scrum-Signature'] = signature if signature
      request.body = body
      response = http.request(request)
      Rails.logger.info("Scrum webhook delivered: #{response.code}")
      succeeded = response.code.to_i >= 200 && response.code.to_i < 300
      ::ScrumWebhookDelivery.record!(url, event, succeeded, response.code.to_i,
                                     succeeded ? nil : "HTTP #{response.code}", payload)
      succeeded
    rescue StandardError => e
      Rails.logger.error("Scrum webhook failed: #{e.class}: #{e.message}")
      ::ScrumWebhookDelivery.record!(url, event, false, nil, "#{e.class}: #{e.message}", payload)
      false
    end

    # sha256=<hex> over the exact body, so a receiver can prove the payload came
    # from this installation. Absent when no secret is configured.
    def self.signature_for(body)
      secret = Scrum::Setting.respond_to?(:webhook_secret) ? Scrum::Setting.webhook_secret.to_s : ''
      return nil if secret.empty?
      "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', secret, body)}"
    end

    def self.blocked_host?(host)
      allowed_address(host).nil?
    end

    # Returns the address to connect to when every resolved address is allowed,
    # nil when the host is missing, unresolvable or points somewhere internal.
    def self.allowed_address(host)
      return nil if host.nil?
      name = host.strip
      return nil if name.empty?
      literal = ip_address(name)
      return nil if literal && blocked_address?(literal)
      return nil if name.downcase == 'localhost'
      addresses = literal ? [literal] : resolved_addresses(name)
      return nil if addresses.empty?
      return nil if addresses.any? { |address| blocked_address?(address) }
      addresses.first.to_s
    end

    def self.resolved_addresses(host)
      Resolv.getaddresses(host).map { |value| ip_address(value) }.compact
    rescue StandardError
      []
    end

    def self.ip_address(value)
      IPAddr.new(value)
    rescue StandardError
      nil
    end

    def self.blocked_address?(address)
      BLOCKED_RANGES.any? { |range| range.include?(address) }
    end

  end
end
