# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Posts a webhook off the request path. Replaces the unmanaged thread the
  # notifier used to spawn, so a failure is retried and visible in the queue.
  class WebhookDeliveryJob < ActiveJob::Base

    queue_as :default

    retry_on StandardError, :wait => :polynomially_longer, :attempts => 3

    def perform(url, payload, event = nil)
      Scrum::WebhookNotifier.notify(url, payload, event)
    end

  end
end
