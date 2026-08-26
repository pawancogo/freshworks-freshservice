# frozen_string_literal: true

module Ticket
  class IntelligentAssignWorker < BaseWorker
    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      item = Account.current.tickets.find_by(display_id: args[:ticket_id])
      return unless item

      # System action checks (only when enqueued from workflow/automation)
      return if system_action?(args) && !should_execute_ia_from_workflow?(item)

      # For system actions: use system user context
      # For bulk actions: set User.current from args
      if system_action?(args)
        service_options = build_user_context_options(args)
        setup_observer_context_for_ia(item)
      else
        set_current_user(args)
        service_options = {}
      end

      Ticket::SuggestAndAssignService.new(workspace: item.workspace, entity: item, options: service_options).call
    rescue => e
      IntelligentAssignment::Logger.log_error(
        exception: e,
        description: "Route-IQ assignment failed for ticket #{args[:ticket_id]}",
        current_account_id: Account.current.id
      )
      raise e
    end

    private

    def system_action?(args)
      args[:system_action].eql?(true)
    end

    def should_execute_ia_from_workflow?(item)
      item.is_a?(Helpdesk::Ticket) &&
        item.group&.intelligent_assignment_enabled? &&
        !agent_already_assigned_in_group?(item)
    end

    def agent_already_assigned_in_group?(item)
      item.responder.present? &&
        item.responder.agent_groups.where(observer: false, group_id: item.group_id).exists?
    end

    def build_user_context_options(args)
      system_user = Account.current.system_user_from_cache
      system_user.make_current

      {
        user_id: system_user.id,
        user_privileges: IntelligentAssignment::Privileges.for(system_user),
        account_id: Account.current.id,
        account_domain: Account.current.full_domain
      }
    end

    def setup_observer_context_for_ia(item)
      # Mark ticket as changed by observer to prevent workflow re-trigger
      item.changed_by_observer = true
    end
  end
end
