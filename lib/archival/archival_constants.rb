# frozen_string_literal: true

module Archival
  module ArchivalConstants

    ARCHIVED_ENTITIES = [:ticket]

    SUPPORTED_ARCHIVE_PERIODS = {
      ticket: [6, 12, 18, 24, 36]
    }

    DEFAULT_MODEL_FIELDS = {
      "Helpdesk::Ticket": [:id, :requester_id, :subject , :ticket_type, :source, :status, :urgency, :priority, :impact, :group_id,
                           :responder_id, :department_id_value, :category, :sub_category, :item_category, :due_by, :frDueBy, :workspace_id, :created_at, :updated_at]
    }

    FILTER_SUPPORTED_FIELDS = {
      "Helpdesk::Ticket": [:tag_ids, :requested_for]
    }

    ARCHIVAL_ASSOCIATION_MAPPING = {
      "tickets": :archived_tickets
    }

    # We will not be creating equivalent fields in LEGO end. This will be stored in json
    DEFAULT_META_FIELDS = {
      "Helpdesk::Ticket": [:id, :display_id, :isescalated, :fr_escalated, :to_email, :email_config_id, :cc_email, :import_id, :created_at, :updated_at]
    }

    DEFAULT_SYMBOLIZING_FIELDS = {
      "Helpdesk::Ticket": [:cc_email]
    }

    ARCHIVAL_MAPPING_CLASS = "Helpdesk::ArchivedDB::Ticket".freeze

    # 12 months default period
    DEFAULT_ARCHIVE_PERIOD = 12
    ARCHIVAL_BO_DISPLAY_ID = "TKT"

    POLYMORPIC_TICKET_MODEL_TYPE = "Helpdesk::ArchivedDB::Ticket"

    ARCHIVED_MAPPING_MODEL = 'Helpdesk::ArchivedDB::Ticket'

    LEGO_DATE_TIME_FORMAT_WITH_PRECESSION = '%Y-%m-%dT%H:%M:%S.%6NZ'

    PARSE_DATES = %w(lifecycle_last_updated_at last_resolved_at).freeze

    def self.job_running?(job_no, job_id, log_prefix)
      Sidekiq::Workers.new.each do |_process_id, _thread_id, work|
        if work['payload']['jid'] == job_id
          Rails.logger.info "#{log_prefix} job_no: #{job_no}, id: #{job_id} is Running"
          return true
        end
      end
      Rails.logger.info "#{log_prefix} job_no: #{job_no}, id: #{job_id} is Not Running"
      false
    end
  end
end
