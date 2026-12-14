# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Inbound build result for an issue. The caller proves itself with the shared
# `ci_token` setting, compared in constant time; no session and no user.
class AgileCiStatusesController < ApplicationController
  skip_before_action :check_if_login_required, :only => [:create]
  skip_before_action :verify_authenticity_token, :only => [:create]

  def create
    unless token_valid?
      render :json => { :errors => ['invalid token'] }, :status => 401
      return
    end

    issue = Issue.find_by(:id => params[:issue_id])
    if issue.nil?
      render :json => { :errors => ['issue not found'] }, :status => 404
      return
    end

    state = params[:state].to_s
    unless AgileCiStatus::STATES.include?(state)
      render :json => { :errors => ['state must be one of passed, failed, running, canceled'] }, :status => 422
      return
    end

    url = params[:url].to_s.presence
    if url && !web_address?(url)
      render :json => { :errors => ['url must start with http:// or https://'] }, :status => 422
      return
    end

    reported_at = parse_reported_at(params[:reported_at])
    if params[:reported_at].present? && reported_at.nil?
      render :json => { :errors => ['reported_at is not a valid time'] }, :status => 422
      return
    end

    status = AgileCiStatus.record!(issue.id, state, params[:ref], url, reported_at, params[:payload])
    if status
      render :json => { :issue_id => issue.id, :state => status.state, :reported_at => status.reported_at },
             :status => 201
    else
      render :json => { :errors => ['build status could not be recorded'] }, :status => 422
    end
  end

  private

  # A build link is rendered as a link, so only a web address is accepted. No
  # regex: a scheme check is a prefix comparison.
  def web_address?(value)
    value.start_with?('http://', 'https://')
  end

  def parse_reported_at(value)
    return nil if value.blank?

    Time.zone.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  # Constant-time comparison: a token that only differs later must not be
  # distinguishable by timing.
  def token_valid?
    expected = ::Scrum::Setting.ci_token.to_s
    given = params[:token].to_s
    return false if expected.empty? || given.empty?

    secure_compare(expected, given)
  end

  def secure_compare(left, right)
    return false unless left.bytesize == right.bytesize

    result = 0
    left.each_byte.with_index { |byte, index| result |= byte ^ right.getbyte(index) }
    result.zero?
  end
end
