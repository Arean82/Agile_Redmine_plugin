# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ScrumWebhookDeliveryTest < ActiveSupport::TestCase

  def setup
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActiveJob::Base.queue_adapter.enqueued_jobs.clear
  end

  def teardown
    ActiveJob::Base.queue_adapter = @previous_adapter
  end

  def test_record_stores_a_success_as_an_http_status
    delivery = ScrumWebhookDelivery.record!('https://example.com/hook', 'sprint_completed',
                                            true, 200, nil, :text => 'done')
    assert delivery.success?
    assert_equal 'HTTP 200', delivery.message
    assert_equal 200, delivery.status_code
  end

  def test_record_keeps_the_failure_reason
    delivery = ScrumWebhookDelivery.record!('https://example.com/hook', 'sprint_completed',
                                            false, nil, 'Net::OpenTimeout: execution expired',
                                            :text => 'done')
    refute delivery.success?
    assert_includes delivery.message, 'Net::OpenTimeout'
  end

  def test_the_payload_round_trips
    delivery = ScrumWebhookDelivery.record!('https://example.com/hook', 'sprint_completed',
                                            true, 200, nil, :text => 'Sprint closed')
    assert_equal({'text' => 'Sprint closed'}, delivery.parsed_payload)
  end

  def test_retry_queues_the_stored_payload
    delivery = ScrumWebhookDelivery.record!('https://example.com/hook', 'sprint_completed',
                                            true, 200, nil, :text => 'Sprint closed')
    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size', 1 do
      assert delivery.retry!
    end
  end

  def test_retry_refuses_an_unreadable_payload
    delivery = ScrumWebhookDelivery.record!('https://example.com/hook', 'x', false, nil, 'boom', 'not json')
    refute delivery.retry!
  end

  def test_describe_falls_back_to_the_status_code
    assert_equal 'HTTP 503', ScrumWebhookDelivery.describe(false, 503, '')
  end

end
