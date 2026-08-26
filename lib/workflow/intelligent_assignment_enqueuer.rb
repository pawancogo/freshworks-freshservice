# frozen_string_literal: true

module Workflow
  # Service to handle Intelligent Assignment worker enqueueing after workflow execution
  class IntelligentAssignmentEnqueuer
    attr_reader :entity, :user

    def initialize(entity:, user: nil)
      @entity = entity
      @user = user
    end

    def call
      return unless should_enqueue_ia?

      enqueue_ia_worker
    end

    private

    def should_enqueue_ia?
      entity.is_a?(Helpdesk::Ticket) && entity.group&.intelligent_assignment_enabled? && !entity.oncall_ticket? && !agent_already_assigned_in_group?
    end

    def agent_already_assigned_in_group?
      return false if entity.responder.blank?

      entity.responder.agent_groups.where(observer: false, group_id: entity.group_id).exists?
    end

    def enqueue_ia_worker
      Ticket::IntelligentAssignWorker.perform_async({
        ticket_id: entity.display_id,
        account_id: entity.account_id,
        acts_as_tenant: true,
        system_action: true
      })
    end
  end
end
