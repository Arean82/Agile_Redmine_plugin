# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class ScrumReportSchedule < ActiveRecord::Base

  SCOPE_TYPES = %w(all_projects project).freeze
  AUDIENCES = %w(project_members roles users emails).freeze

  belongs_to :project
  belongs_to :author, :class_name => 'User', :foreign_key => 'author_id'

  validates_presence_of :name
  validates_length_of :name, :maximum => 120
  validates_inclusion_of :scope_type, :in => SCOPE_TYPES
  validates_inclusion_of :audience, :in => AUDIENCES
  validates_presence_of :project_id, :if => Proc.new { |schedule| schedule.scope_type == 'project' }
  validate :cron_must_be_valid
  validate :timezone_must_be_known
  validate :audience_must_be_filled

  before_validation :normalise
  before_save :refresh_next_run_at

  scope :enabled, -> { where(:enabled => true) }
  scope :due, -> { enabled.where('next_run_at IS NOT NULL AND next_run_at <= ?', Time.now) }

  def cron_expression
    @cron_expression ||= Scrum::CronExpression.new(cron)
  end

  def describe_cron
    cron_expression.describe
  end

  # Recipients grouped so a "per user" audience can get one mail each while a
  # shared audience gets a single mail with everyone in the To field.
  def recipient_groups
    case audience
    when 'emails'
      groups = reportable_emails
      groups.empty? ? [] : [groups]
    when 'users'
      User.where(:id => audience_id_list).select { |user| reportable?(user) }.map { |user| [user.mail] }
    when 'roles'
      role_ids = audience_id_list
      members = project_members_for_scope
      selected = members.select do |member|
        member.roles.any? { |role| role_ids.include?(role.id) }
      end
      mails = selected.map { |member| member.user.mail if reportable?(member.user) }.compact.uniq
      mails.empty? ? [] : [mails]
    else
      mails = project_members_for_scope.map { |member| member.user.mail if reportable?(member.user) }.compact.uniq
      mails.empty? ? [] : [mails]
    end
  end

  # A typed address is excluded when it belongs to a user who opted out, so the
  # opt-out cannot be bypassed by typing the address by hand. The set can be
  # passed in when several schedules are evaluated on the same page.
  def reportable_emails(opted_out_emails = nil)
    return [] if email_list.empty?
    blocked = opted_out_emails || ScrumReportOptout.opted_out_emails
    email_list.reject { |mail| blocked.include?(mail.downcase) }
  end

  # A user who opted out is removed from every audience, including the ones an
  # administrator controls.
  def reportable?(user)
    return false if user.nil?
    return false if user.mail.blank?
    !ScrumReportOptout.opted_out?(user)
  end

  def target_projects
    if scope_type == 'project'
      project ? [project] : []
    else
      Project.active.has_module(:scrum).to_a
    end
  end

  # Cheaper estimate for the admin list: counts only, no recipient objects. A
  # project-scoped schedule always targets exactly one project whichever total is
  # passed in for the all-projects case.
  def estimated_delivery_count(opted_out_ids, opted_out_emails = nil, project_count = nil)
    projects = scope_type == 'project' ? 1 : (project_count || target_projects.size)
    groups = case audience
             when 'emails'
               reportable_emails(opted_out_emails).any? ? 1 : 0
             when 'users'
               (audience_id_list - opted_out_ids).size
             when 'roles'
               member_count_for_roles(opted_out_ids) > 0 ? 1 : 0
             else
               member_count(opted_out_ids) > 0 ? 1 : 0
             end
    groups * projects
  end

  # Conditional update: only the process that still sees the old last_run_at
  # wins, so two overlapping runner ticks cannot both deliver.
  def claim_run!(status)
    previous = last_run_at
    condition = if previous.nil?
                  'last_run_at IS NULL'
                else
                  'last_run_at = ?'
                end
    arguments = previous.nil? ? [] : [previous]
    updated = self.class.where(:id => id).where(condition, *arguments)
                        .update_all(:last_run_at => Time.now, :last_status => status,
                                    :next_run_at => next_run_at_from(Time.now))
    updated == 1
  end

  def next_run_at_from(time)
    zone = ActiveSupport::TimeZone[timezone.to_s] || Time.zone
    expression = cron_expression
    candidate = expression.next_after(time.in_time_zone(zone))
    candidate && candidate.utc
  end

  private

  def normalise
    self.name = name.to_s.strip
    self.cron = cron.to_s.split(' ').join(' ')
    self.timezone = timezone.to_s.strip
  end

  def cron_must_be_valid
    return if cron.to_s.strip.empty?
    expression = Scrum::CronExpression.new(cron)
    return if expression.valid?
    if expression.errors.empty?
      errors.add(:cron, :invalid)
    else
      expression.errors.each { |message| errors.add(:cron, message) }
    end
  end

  def timezone_must_be_known
    return if timezone.blank?
    return if ActiveSupport::TimeZone[timezone]
    errors.add(:timezone, :invalid)
  end

  def audience_must_be_filled
    case audience
    when 'emails'
      errors.add(:emails, :blank) if email_list.empty?
    when 'users', 'roles'
      errors.add(:audience_ids, :blank) if audience_id_list.empty?
    end
  end

  def refresh_next_run_at
    self.next_run_at = enabled? ? next_run_at_from(Time.now) : nil
  end

  def email_list
    emails.to_s.split(',').map { |value| value.strip }.reject(&:empty?)
  end

  def audience_id_list
    audience_ids.to_s.split(',').map { |value| value.strip }.reject(&:empty?).map(&:to_i)
  end

  def project_members_for_scope
    target_projects.flat_map { |target| target.members.includes(:user, :roles).to_a }
  end

  def member_count(opted_out_ids)
    project_members_for_scope.count do |member|
      reportable_user?(member.user, opted_out_ids)
    end
  end

  def member_count_for_roles(opted_out_ids)
    role_ids = audience_id_list
    project_members_for_scope.count do |member|
      member.roles.any? { |role| role_ids.include?(role.id) } &&
        reportable_user?(member.user, opted_out_ids)
    end
  end

  def reportable_user?(user, opted_out_ids)
    return false if user.nil?
    return false if user.mail.blank?
    !opted_out_ids.include?(user.id)
  end

end
