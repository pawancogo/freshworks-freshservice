class Helpdesk::Ticket
  module Validations
    extend ActiveSupport::Concern

  included do
  include ClosureRulesUtil

	validates_presence_of :requester_id, :message => "should be a valid email address"
  validates_numericality_of :source, :status, :only_integer => true
  validates_numericality_of :requester_id, :responder_id, :only_integer => true, :allow_nil => true
  validates_inclusion_of :priority, :in => ::TicketConstants::PRIORITY_TOKEN_BY_KEY.keys, :message=>"should be a valid priority" #for api
  validates_inclusion_of :source, :in => lambda { |ticket| 
    ::Helpdesk::TicketSource.sources_key_by_name(ticket.account).keys 
  }
  # is not being used
  # validates_uniqueness_of :display_id, :scope => :account_id, :allow_nil => true, :on => :create, :unless => :has_redis_feature?
  validate :due_by_validation, :if => :due_by
  validate :frDueBy_validation, :if => :frDueBy
  validate :acknowldege_validations, if: :acknowledged_by_id_changed?
  validate :status_page_ref_id_validations, if: -> { status_page_ref_id_changed? && status_page_ref_id.present? }
  validate :validate_major_incident, if: :mim_changes?
  validate :validate_workspace_changes, on: :update, unless: :via_ws_migration_tool?
  validate :planned_effort_value
  before_validation :form_dates
  validate :date_validation

  validate on: :create do |ticket|
    req = ticket.requester
    if req
      ticket.spam = true if req.deleted?
      if req.blocked?
        ticket.errors.add(:base, code: :blocked_user_cannot_create_ticket, message: I18n.t('ticket.errors.blocked_user_cannot_create_ticket', user_name: req.name))
      end
    end
  end

  validate on: :create do |ticket|
    if (ticket.cc_email && ticket.cc_email[:cc_emails] && 
      ticket.cc_email[:cc_emails].count > ::TicketConstants.max_email_count)
      ticket.errors.add(:base, "You have exceeded the limit of #{::TicketConstants.max_email_count} cc emails for this ticket")
    end
  end

  validate do
    unless skip_closure_rules
      closure_rules_validation(self) if ::User.current&.agent? && accessible_in_helpdesk?(::User.current)
    end
  end

  validate :assigning_deactivated_agent?, if: -> { ::User.current }
  validate :workspace_id_validation, if: :workspace_id
  validate_for_account :validate_service_request_client_restrictions, on: :update, if: -> { service_request? && workspace_id_changed? }, mode: :msp
  end
  
  def due_by_validation
    self.errors.add(:base, t('helpdesk.tickets.show.due_date.earlier_date_and_time')) if due_by < created_at_date
  end

  def workspace_id_validation
    errors.add(:base, t('helpdesk.tickets.show.archived_workspace')) if account.archived_ws_ids_from_cache.include?(workspace_id)
  end

  def frDueBy_validation
     self.errors.add(:base, t('helpdesk.tickets.show.due_date.earlier_date_and_time')) if frDueBy < created_at_date
  end
 
  def created_at_date #To handle API call having frDueBy and due_by without created_at
    created_at || Time.zone.now
  end

  def assigning_deactivated_agent?
    if responder_id_changed? && self.responder_id && self.account.deactivated_agents_from_cache.detect { |agent| agent.user_id == self.responder_id }.present?
      self.errors.add(:responder_id, I18n.t("js_translations.deactivation.agent_msg"))
    end
  end

  def acknowldege_validations
    errors.add(:acknowledged_by_id, I18n.t('ticket.oncall.invalid_ticket')) unless oncall_ticket?
    errors.add(:acknowledged_by_id, I18n.t('ticket.oncall.acknowledge_closed_ticket')) unless active?
    errors.add(:acknowledged_by_id, I18n.t('ticket.oncall.acknowledge_spam_ticket')) unless visible?
    errors.add(:acknowledged_by_id, I18n.t('ticket.oncall.already_acknowledged')) if acknowledged_by_id_was && acknowledged_by_id
  end

  def status_page_ref_id_validations
    errors.add(:status_page_ref_id, I18n.t('ticket.status_page.invalid_ticket')) unless status_page_ticket?
    errors.add(:status_page_ref_id, I18n.t('ticket.status_page.publish_closed_ticket')) unless active?
    errors.add(:status_page_ref_id, I18n.t('ticket.status_page.publish_spam_ticket')) unless visible?
  end

  def planned_effort_value
    errors.add(:planned_effort, I18n.t('errors.maximum_effort_limit')) if planned_effort_in_minutes.to_i >= PlanningConcern::MAX_EFFORT
  end

  private

  def validate_major_incident
    errors.add(:ticket_type, I18n.t('ticket.major_inc_mgmt.invalid_action')) if mim_changes? &&
      !(valid_create_mi? || valid_promote_to_mi? || valid_demote_mi?)
  end

  def mim_changes?
    return false unless ticket_type_changed?
    ticket_type_was.eql?(::TicketConstants::MAJOR_INCIDENT) || major_incident?
  end

  def valid_create_mi?
    Current::MajorIncident.mim_event? && ticket_type_was.nil? && major_incident?
  end

  def valid_promote_to_mi?
    # we allow promote if it is happening via automation, wf_process_id would be set in current thread in that case alone
    (Current::MajorIncident.mim_event? || Current.wf_process_id.present?) && incident_to_major_incident?
  end

  def valid_demote_mi?
    # we allow demote if it is happening via automation, wf_process_id/wf_event_trigger_ids would be set in current thread in that case alone
    (Current::MajorIncident.mim_event? || Current.wf_process_id.present? || Current.wf_event_trigger_ids.present?) && major_incident_to_incident?
  end

  # this is temporary check as soon major_incident too will start supporting movement to other workspace
  def validate_workspace_changes
    return unless workspace_id_changed?
    return unless major_incident?
    # translation is not required here as its a temporary check and not readable by user.
    errors.add(:workspace_id, 'Major incident cannot be moved to other workspace.')
  end

  def validate_service_request_client_restrictions
    errors.add(:workspace_id, I18n.t('api_error_messages.move.invalid_sr_change_client'))
  end
  end
end
