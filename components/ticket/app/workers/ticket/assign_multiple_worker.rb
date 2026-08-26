# frozen_string_literal: true

module Ticket
  class AssignMultipleWorker < BaseWorker

    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      group_id, responder_id, agent_groups = args.values_at(:group_id, :responder_id, :agent_groups)
      items = Account.current.tickets.where(display_id: args[:ticket_display_ids])
      items.each do |item|
        if group_id
          item.group_id = group_id
          item.responder_id = responder_id
        elsif item.group_id.nil? || agent_groups.include?(item.group_id)
          item.responder_id = responder_id
        end
        item.save
      end
    end
  end
end
