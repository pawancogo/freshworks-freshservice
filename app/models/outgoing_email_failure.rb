# frozen_string_literal: true
class OutgoingEmailFailure < ApplicationRecord
  include Workflow::Inherits::HasWorkflow
  include Va::Observer::Util

  self.primary_key = :id
  belongs_to_account
  belongs_to :failable, polymorphic: true
  validates :account_id, :email_type, :email, :failure_reason, presence: true
  before_create :update_model_changes

  # Set by OutgoingEmailEventProcessor when payload has skip_email_failure_workflow (header echoed).
  # When true, process_wf_after_create will not enqueue the workflow (event is still processed and OEF saved).
  attr_accessor :skip_workflow_enqueue

  def update_model_changes
    @model_changes ||= {}
    @model_changes[:email_delivery_failed] = true
  end

  def process_wf_after_create
    return if !Account.current.er_system_events? || skip_workflow_enqueue
    LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, filter_events) unless duplicate_failure_exists?
  end

  def filter_events
    entity = workflow_entity_for_ticket
    {
      current_events: model_changes,
      mod_id: entity.id,
      mod_class: entity.class.name,
      user_id: system_user_id,
      acts_as_tenant: true,
      account_id: Account.current.id,
      system_trigger: system_trigger?,
      wf_event_trigger_ids: Current.wf_event_trigger_ids,
      portal_id: Portal.current&.id,
      system_event: true
    }
  end

  def can_process_wf_after_update?
    false
  end

  def can_process_wf_after_destroy?
    false
  end

  private

  # Workflow for email failure runs on ticket module only. Return the ticket when failable is a
  # Helpdesk::Ticket or a Helpdesk::Note whose notable is a ticket; otherwise nil (do not trigger).
  def workflow_entity_for_ticket
    if failable.is_a?(Helpdesk::Note)
      failable.notable
    else
      failable
    end
  end

  def duplicate_failure_exists?
    Account.current.outgoing_email_failures.where(
      email_type: email_type,
      failure_reason: failure_reason,
      failable_id: failable_id,
      failable_type: failable_type
    ).where.not(id: id).exists?
  end
end
