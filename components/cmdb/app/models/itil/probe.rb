# encoding: utf-8
class Itil::Probe < ApplicationRecord
  
  include Cmdb::Client::SerialNumberHandler
  include Cmdb::CmdbHelper

  attr_accessor :reports_users
  attr_accessor :send_scan_report, :send_error_report, :send_inactive_report, :reports_user_ids, :report_at, :report_day

  self.table_name = "itil_probes"

  belongs_to_account

  serialize :reports_configuration, HashWithIndifferentAccess

  has_many :config_items, class_name: 'Cmdb::ConfigItem', as: :author, dependent: :destroy
  has_many :scan_agents, class_name: 'Itil::ScanAgent'
  has_many :probe_data_trends, class_name: 'Itil::ProbeDataTrend', dependent: :destroy
  belongs_to :location, class_name: 'Cmdb::Location'
  belongs_to :ad_user_field_mapping, class_name: 'Cmdb::AdUserFieldMapping'
  belongs_to :user, class_name: "User", foreign_key: 'managed_by'

  scope :visible, -> { where(deleted: false) }

  before_save :set_default_field_map
  before_update :report_time_to_utc, if: -> { reports_configuration_changed? && scan_report_enabled? }
  after_save :trigger_kairos_schedule, if: :saved_change_to_reports_configuration?
  after_save :set_users_import_notification
  after_update :update_ci_location, if: :saved_change_to_location_id?

  xss_sanitize only: [:name, :version, :host_os, :host_name, :ip_address, :serial_number ], plain_sanitizer: [ :name, :version, :host_os, :host_name, :ip_address, :serial_number ]

  TYPE = { discovery: 1, sccm: 2 }
  PROBE_STATUS = [
            [ 1, 'enabled', :enabled ],
            [ 2, 'scan_agent.active', :active ],
            [ 3, 'scan_agent.inactive', :inactive ],
            [ 4, 'admin.workflow.error', :crashed ],
            [ 5, 'admin.workflow.error', :config_error ],
            [ 6, 'disabled', :disabled ]
          ]
  STATUS = Hash[PROBE_STATUS.map { |i| [i[2], i[0]] }]
  STATUS_NAMES_BY_KEY = Hash[PROBE_STATUS.map { |i| [i[0], i[1]] }]

  def self.current
    Thread.current[:probe]
  end

  def self.current=(o)
    raise(ArgumentError,
        "Expected an object of class '#{self}', got #{o.inspect}") unless (o.is_a?(self) || o.nil?)
    Thread.current[:probe] = o
  end

  def make_current
    Thread.current[:probe] = self
  end

  def self.reset_current
    Thread.current[:probe] = nil
  end

  def visible?
    !deleted
  end

  def is_active?
    !self.deleted && self.active
  end

  def has_agent_feature?
    version.to_f >= 1.11
  end

  def serial_number=(value)
    self[:serial_number] = filter_serial_number(RailsFullSanitizer.sanitize(value))
  end

  def ad_field_map_supported?
    !(sccm? || version.to_f < 1.28)
  end
  
  def sccm?
    self.configuration_type == Itil::Probe::TYPE[:sccm]
  end

  def jwt_access_key
    JWT.encode({'id' => self.id}, jwt_access_key_secret)
  end

  def jwt_access_key_secret
    "#{self.created_at.to_fs(:db)}_#{self.account_id}"
  end

  def trigger_kairos_schedule
    report_config_changes = saved_changes['reports_configuration']
    return if !(report_config_changes.first.dig('send_scan_report', 'is_enabled').present? || report_config_changes.last.dig('send_scan_report', 'is_enabled').present?)
    return unless configs_changed?(report_config_changes)
    was_scan_report_enabled = report_config_changes.first.dig('send_scan_report', 'is_enabled')
    is_scan_report_enabled = report_config_changes.last.dig('send_scan_report', 'is_enabled')
    schedule_kairos_job(was_scan_report_enabled, is_scan_report_enabled)
  end

  def schedule_kairos_job(was_scan_report_enabled, is_scan_report_enabled)
    if is_scan_report_enabled
      if immediate_schedule?
        Cmdb::Client::ProbeReportsScheduler.new(id, reports_configuration['send_scan_report'], true).add_schedule
      else
        Cmdb::Client::ProbeReportsScheduler.new(id, reports_configuration['send_scan_report']).add_schedule
      end
    elsif was_scan_report_enabled && !is_scan_report_enabled
      Cmdb::Client::ProbeReportsScheduler.new(id).remove_schedule
    end
  end

  def immediate_schedule?
    configured_time = reports_configuration['send_scan_report']['report_at'].in_time_zone('UTC')
    utc_time = Time.now.utc
    (configured_time > utc_time) && (((configured_time - utc_time) / 1.hour).round <= 1)
  end

  def field_mapping_changed?
    $redis_others.get(Itil::RedisKeys::NOTIFY_AD_USER_SYNC % { account_id: self.account_id, probe_id: self.id}).present?
  end

  def report_recipients
    return [] if reports_configuration['reports_user_ids'].blank?
    Account.current.users.where(id: reports_configuration['reports_user_ids'])
      .joins('INNER JOIN user_emails ON user_emails.account_id = users.account_id AND user_emails.user_id = users.id AND user_emails.primary_role = 1')
      .select('user_emails.email').map(&:email).join(',')
  end

  def report_time_to_utc
    report_at = reports_configuration['send_scan_report']['report_at'] # time will be in string 'HH:MM' format
    report_time_zone = Time.find_zone(User.current.time_zone).parse(report_at)
    report_time_utc = report_time_zone.dup.utc
    reports_configuration['send_scan_report']['report_at'] = report_time_utc
    format_report_day(report_time_zone, report_time_utc, true)
  end

  def report_time_in_user_zone
    report_at = reports_configuration['send_scan_report']['report_at'] # time will be in UTC format
    report_time_zone = report_at.in_time_zone(User.current.time_zone)
    reports_configuration['send_scan_report']['report_at'] = "#{report_time_zone.hour}:#{report_time_zone.min}"
    format_report_day(report_time_zone, report_at, false)
  end

  private

  def configs_changed?(report_config_changes)
    is_changed = false
    %w(is_enabled report_at reports_frequency report_day).each do |prop|
      is_changed = report_config_changes.first.dig('send_scan_report', prop) != report_config_changes.last.dig('send_scan_report', prop)
      break if is_changed
    end
    is_changed
  end

  def format_report_day(report_time_zone, report_time_utc, is_to_utc)
    return if report_time_zone.day == report_time_utc.day || reports_configuration.dig('send_scan_report', 'report_day').blank?
    # adjusting the scheduled day according to UTC time
    report_day = reports_configuration['send_scan_report']['report_day'].to_i
    is_increment = is_to_utc ? (report_time_zone.day < report_time_utc.day) : (report_time_zone.day > report_time_utc.day)
    reports_configuration['send_scan_report']['report_day'] = is_increment ? ((report_day + 1) % 7) : ((report_day - 1) % 7)
  end

  def scan_report_enabled?
    reports_configuration.dig('send_scan_report', 'is_enabled') && reports_configuration.dig('send_scan_report', 'report_at').present?
  end

    def update_ci_location
      previous_location = location_id_before_last_save
      location_condition = previous_location.blank? ? 'location_id is NULL' : "location_id is NULL OR location_id = #{previous_location}"
      asset_update_condition = "author_id = #{id} AND author_type = '#{self.class.name}' AND (#{location_condition})"
      # Running cofigitem location update at the Background
      SidekiqWorker.enqueue(Asset::AssetBulkUpdateWorker,  {
        condition: asset_update_condition, attributes: { location_id: location_id }
      }) if config_items.select(:id).where(location_condition).exists?
    end

    def set_default_field_map
      # if probe is deleted, we hide it from UI, the user could not delete the filed mapping if it is not set to default
      self.ad_user_field_mapping = Cmdb::AdUserFieldMapping.default_mappings.first if ad_user_field_mapping_id.nil? || deleted_changed?
    end

    def set_users_import_notification
      $redis_others.set(Itil::RedisKeys::NOTIFY_AD_USER_SYNC % { account_id: account_id, probe_id: id}, 1) if saved_change_to_ad_user_field_mapping_id?
    end
end
