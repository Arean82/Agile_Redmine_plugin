# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The webhook posts to a URL an administrator types in, so the address guard is
# security relevant: it must hold for literal addresses and for hostnames, which
# have to be resolved before the check.
class WebhookNotifierTest < ActiveSupport::TestCase

  def test_blocks_localhost
    assert Scrum::WebhookNotifier.blocked_host?('localhost')
    assert Scrum::WebhookNotifier.blocked_host?('LOCALHOST')
  end

  def test_blocks_literal_private_and_special_ranges
    %w(127.0.0.1 10.1.2.3 169.254.1.1 172.16.5.4 192.168.0.9 0.0.0.0
       224.0.0.1 100.64.0.1 255.255.255.255 ::1 fe80::1 fd00::1).each do |address|
      assert Scrum::WebhookNotifier.blocked_host?(address), "#{address} should be blocked"
    end
  end

  def test_allows_literal_public_address
    refute Scrum::WebhookNotifier.blocked_host?('93.184.216.34')
    refute Scrum::WebhookNotifier.blocked_host?('2001:4860:4860::8888')
  end

  def test_blocks_hostname_that_resolves_to_a_private_address
    Resolv.stubs(:getaddresses).with('internal.example.com').returns(['127.0.0.1'])
    assert Scrum::WebhookNotifier.blocked_host?('internal.example.com')
  end

  def test_blocks_hostname_when_any_address_is_private
    Resolv.stubs(:getaddresses).with('mixed.example.com').returns(['93.184.216.34', '10.0.0.7'])
    assert Scrum::WebhookNotifier.blocked_host?('mixed.example.com')
  end

  def test_allows_hostname_that_resolves_to_a_public_address
    Resolv.stubs(:getaddresses).with('hooks.example.com').returns(['93.184.216.34'])
    refute Scrum::WebhookNotifier.blocked_host?('hooks.example.com')
  end

  def test_blocks_unresolvable_hostname
    Resolv.stubs(:getaddresses).with('nowhere.invalid').returns([])
    assert Scrum::WebhookNotifier.blocked_host?('nowhere.invalid')
  end

  def test_blocks_blank_host
    assert Scrum::WebhookNotifier.blocked_host?(nil)
    assert Scrum::WebhookNotifier.blocked_host?('')
    assert Scrum::WebhookNotifier.blocked_host?('   ')
  end

  def test_notify_refuses_unsupported_scheme_without_raising
    assert_equal false, Scrum::WebhookNotifier.notify('ftp://example.com/hook', :text => 'x')
  end

  def test_notify_refuses_a_blocked_host_without_connecting
    assert_equal false, Scrum::WebhookNotifier.notify('http://127.0.0.1/hook', :text => 'x')
  end

  def test_allowed_address_pins_the_resolved_address
    Resolv.stubs(:getaddresses).with('hooks.example.com').returns(['93.184.216.34'])
    assert_equal '93.184.216.34', Scrum::WebhookNotifier.allowed_address('hooks.example.com')
  end

  def test_allowed_address_is_nil_for_a_blocked_host
    Resolv.stubs(:getaddresses).with('internal.example.com').returns(['10.0.0.7'])
    assert_nil Scrum::WebhookNotifier.allowed_address('internal.example.com')
    assert_nil Scrum::WebhookNotifier.allowed_address('127.0.0.1')
    assert_nil Scrum::WebhookNotifier.allowed_address(nil)
  end

  def test_notify_later_queues_the_delivery
    previous = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActiveJob::Base.queue_adapter.enqueued_jobs.clear

    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size', 1 do
      Scrum::WebhookNotifier.notify_later('http://127.0.0.1/hook', :text => 'x')
    end
    assert_equal 'Scrum::WebhookDeliveryJob',
                 ActiveJob::Base.queue_adapter.enqueued_jobs.last[:job].to_s
  ensure
    ActiveJob::Base.queue_adapter = previous
  end

end
