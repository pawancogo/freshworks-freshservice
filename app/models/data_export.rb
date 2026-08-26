class DataExport < ApplicationRecord
  self.primary_key = :id
  belongs_to_account
  belongs_to :user

  include ::UtilityConcerns::CentralService

  has_one :attachment, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy

  validate :validate_options, on: :create

  attr_accessor :client_ip

  EXPORT_TYPE = {
    backup: 1,
    ticket: 2,
    contact: 3,
    company: 4,
    agent: 6,
    itil_custom_report: 96,
    release: 97,
    change: 98,
    problem: 99,
    ci: 100,
    contract: 101,
    project_time_sheets: 102,
    application: 103,
    application_installation: 104,
    application_user: 105,
    asset_installation: 106,
    purchase_order: 107,
    business_object_record: 108,
    product: 109,
    vendor: 110,
    cab: 111,
    department: 112,
    oncall: 113,
    pir: 114,
    archive_ticket: 115,
    archived_backup: 116,
    pir_template: 117,
    location: 118,
    workspace: 119
  }

  TICKET_EXPORT_LIMIT = 3

  EXPORT_DATA_SPLIT_LIMIT = 5000

  TPCR_EXPORT_DATA_SPLIT_LIMIT = 10000

  ARCHIVED_TICKET_EXPORT_LIMIT = 50000

  MAX_BATCH_LIMIT = 10

  EXPORT_ARCHIVED_DATA_SPLIT_LIMIT = 5

  # SPLIT_COUNT_SIZE = 4

  DATA_EXPORT_NO_BATCH = 1

  EXPORT_STATUS = {
    started: 1,
    file_created: 2,
    file_uploaded: 3,
    completed: 4,
    terminated: 5
  }

  EXPORT_SET = 'EXPORT_SET'

  EXPORT_BATCH_STATUS = {
    enqueued: 1,
    started: 2,
    completed: 3
  }

  TICKET_BATCH_EXPORT_STATUS = {
    enqueued: 1,
    started: 2,
    file_created: 3,
    file_uploaded: 4,
    completed: 5
  }

  NON_COMPLETED_STATUSES = [1, 2, 3, 4]

  TICKET_BATCH_SIZE = 300
  USER_BATCH_SIZE = 1000

  SINGLE_BATCH_MODULES = %w(Solutions Groups Departments Companies Workspaces).freeze
  GLOBAL_WORKSPACE_MODULES = %w(Solutions Users Groups Departments Companies Workspaces).freeze

  scope :ticket_export, -> { where(source: EXPORT_TYPE[:ticket]).order(:id) }
  scope :archive_ticket_export, -> { where(source: EXPORT_TYPE[:archive_ticket]).order(:id) }
  scope :data_backup, -> { where(source: EXPORT_TYPE[:backup]).limit(1) }
  scope :archived_data_backup, -> { where(source: EXPORT_TYPE[:archived_backup]).limit(1) }
  scope :contact_export, -> { where(source: EXPORT_TYPE[:contact]) }
  scope :company_export, -> { where(source: EXPORT_TYPE[:company]) }
  scope :agent_export, -> { where(source: EXPORT_TYPE[:agent]) }
  scope :department_export, -> { where(source: EXPORT_TYPE[:department]) }
  scope :project_time_sheets_export, -> { where(source: EXPORT_TYPE[:project_time_sheets]) }
  scope :of_type, lambda { |type|
    where(source: EXPORT_TYPE[type.to_sym]).order(:id)
  }
  scope :location_export, -> { where(source: EXPORT_TYPE[:location]).order(:id) }

  scope :workspace_export, -> { where(source: EXPORT_TYPE[:workspace]).order(:id) }

  central_publishable central_target: :data_export, blueprint: DataExportBlueprint, on: %i[create]

  delegate :validate_options, to: :export_options_service
  delegate :push_to_central_v2?, to: :export_options_service

  def workspace_id
    return options['workspace_id'] if options.present?

    Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def export_options_service
    @export_options_service ||= begin
      service_class = Export::Options::ExportOptionsServiceRegistry.fetch_service(source)
      export_options = options if service_class.audit_enabled?
      service_class.new(export_options)
    end
  end

  def collect_model_changes
    super

    @central_changes.delete(:options)
    @central_changes.merge!(export_options_service.collect_central_options_changes)
  end

  def event_info_for_central_v2
    event_info = super
    event_info[:ip_address] = client_ip if client_ip
    event_info
  end

  def export_ticket_status_hash
    Redis::RedisKeys.multi_key(:export_batch_status, Account.current.id, Workspace.current.try(:display_id))
  end

  def export_archived_ticket_status_hash
    Redis::RedisKeys.key(:export_archived_batch_status, Account.current.id)
  end

  def export_user_status_hash
    Redis::RedisKeys.multi_key(:export_batch_user_status, Account.current.id, Workspace.current.try(:display_id))
  end

  def export_data_hash
    Redis::RedisKeys.multi_key(:export_data_count, Account.current.id, Workspace.current.try(:display_id))
  end

  def export_archived_data_hash
    Redis::RedisKeys.key(:export_archived_data_count, Account.current.id)
  end

  def ticket_export_batch_status_hash
    Redis::RedisKeys.multi_key(:ticket_export_batch_status_v2, Account.current.id, id)
  end

  def archived_ticket_export_batch_status_hash
    Redis::RedisKeys.multi_key(:archived_ticket_export_batch_status, Account.current.id, id)
  end

  def archived_ticket_export_outer_batch_status_hash
    Redis::RedisKeys.multi_key(:archived_ticket_export_outer_batch_status, Account.current.id, id)
  end

  def itil_export_batch_status_hash
    Redis::RedisKeys.multi_key(:itil_export_batch_status, Account.current.id, id)
  end

  def owner?(downloader)
    user_id && downloader && (user_id == downloader.id)
  end

  def started!
    update(status: EXPORT_STATUS[:started])
  end

  def file_created!
    update(status: EXPORT_STATUS[:file_created])
  end

  def file_uploaded!
    update(status: EXPORT_STATUS[:file_uploaded])
  end

  def completed!
    update(status: EXPORT_STATUS[:completed])
  end

  def failure!(error)
    update(last_error: error)
  end

  def completed?
    [EXPORT_STATUS[:completed], 0].include? status
  end

  def terminated?
    [EXPORT_STATUS[:terminated]].include? status
  end

  def file_uploaded?
   status.eql?(EXPORT_STATUS[:file_uploaded])
  end

  def save_hash!(hash)
    update(token: hash)
  end

  def terminated!(error)
    update(status: EXPORT_STATUS[:terminated], last_error: error)
  end
end
