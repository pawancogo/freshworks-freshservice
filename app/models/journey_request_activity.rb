# frozen_string_literal: true

class JourneyRequestActivity < ApplicationRecord
  include Tableless
  include ::UtilityConcerns::CentralService
  include JourneyModelMethods
  include Itil::ApprovalReminderMethods
  REQUESTED_STATUS = 0
  JOURNEY_SOURCE = 19

  # Use a non-existent column for STI so the actual :type attribute (activity type: PLAIN, FORM, etc.)
  # is not interpreted as the inheritance discriminator (which would raise for values like "0" or "PLAIN").
  self.inheritance_column = :_type_disabled

  attribute :id, :big_integer
  attribute :account_id, :big_integer
  attribute :display_id, :big_integer
  attribute :human_display_id, :string
  attribute :journey_request_id, :big_integer
  attribute :journey_request_phase_id, :big_integer
  attribute :parent_id, :big_integer
  attribute :activity_config_id, :big_integer
  attribute :type, :integer
  attribute :title, :text
  attribute :status, :string
  attribute :comment, :json
  attribute :assignee_id, :big_integer
  attribute :conditions, :json
  attribute :data, :json
  attribute :due_date, :datetime
  attribute :closed_date, :datetime
  attribute :created_at, :datetime
  attribute :updated_at, :datetime
  attribute :group_id, :big_integer
  attribute :workspace_id, :integer
  attribute :activity_id, :big_integer
  attribute :state, :string
  attribute :journey_type_id, :integer
  attribute :approval_status, :integer

  belongs_to_account

  # Use own workspace_id when set; otherwise fall back to journey's.
  def workspace_id
    super || journey&.workspace_id
  end

  # Map name from title for autocomplete compatibility
  def name
    title
  end

  def journey_display_name
    "JNY-#{journey_request_id}"
  end

  def subject
    title.to_s
  end

  def requester_name
    journey&.requester&.name
  end

  def requester
    journey&.requester
  end

  def description
    title.to_s
  end

  def description_html
    ERB::Util.h(description)
  end

  def all_attachments
    []
  end

  def attachments
    []
  end

  def cloud_files
    []
  end

  def self.build(ids = nil)
    ids = Array(ids)
    Journeys::JourneyService.new.journey_request_activity_objects_response(ids, latest: false)
  end

  def self.build_journey_request_activity(ids = nil)
    build(ids)
  end

  def approval_status=(value)
    self.data ||= {}
    self.data['source'] ||= {}
    self.data['source']['approval_chain'] ||= {}
    self.data['source']['approval_chain']['status'] = value
    write_attribute(:approval_status, value)
  end

  # used in the approval list page to display the source of the approval
  def source_name
    TicketConstants.translate_source_name(JOURNEY_SOURCE)
  end

  def approval_status
    data&.dig('source', 'approval_chain', 'status') || read_attribute(:approval_status)
  end

  def notifiable?
    approval_status == REQUESTED_STATUS
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def notification_workspace
    Account.current.global_workspace_from_cache
  end

  # Used when building approval portal URLs in email templates (e.g. ApprovalRecordDrop#portal_url).
  def portal_host
    Account.current.host
  end

  def reply_email_config
    Account.current.primary_email_config
  end

  # Tabless model: no db persist. but this function is getting called from the approval service
  def update_columns(...)
    true
  end

  # Tableless model: no DB persist. Update attributes and run approval-status-change logic (reminders) explicitly.
  def set_approval_status(status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested], _approval)
    Rails.logger.info("set_approval_status #{status} for JourneyRequestActivity #{id}")
    previous = approval_status

    return unless previous != status

    self.approval_status = status
    check_approval_reminders
  end

  # Used by Liquid in approval email templates (e.g. {{ task.title }}, {{ task.name }}).
  # Returns a drop that mirrors email_placeholder structure, same pattern as Approval::Record::Base#to_liquid -> Itil::ApprovalRecordDrop.
  def to_liquid
    @journey_request_activity_drop ||= Itil::JourneyRequestActivityDrop.new(self)
  end

  def self.find_by(condition)
    id = condition[:id]
    return nil if id.blank?
    build(Array(id)).first
  end

  def blueprint
    Journeys::JourneyRequestBlueprint
  end

  def journey
    @journey ||= Journey.build_by_display_id(journey_request_id).first
  end

  def reply_email_config
    primary_config = Account.current.primary_email_config
    return primary_config unless Account.current.multiple_portals_itsm_enabled?

    workspace.primary_email_config.presence || primary_config
  end
end
