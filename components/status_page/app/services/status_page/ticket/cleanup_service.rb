# frozen_string_literal: true

module StatusPage
  module Ticket
    # Service for cleaning up ticket module mappings
    class CleanupService < ModuleMappings::CleanupService
      private

      def module_type_value
        Constants::MODULE_TYPES['Helpdesk::Ticket'.to_sym]
      end

      # module_ids are ticket ids
      # Using individual updates to trigger callbacks (central push, ES reindex)
      # Alternate approach: itil/department.rb (line 417-418) - Execute update_all first and then trigger es callbacks
      # in different sidekiq jobs. But this approach will have one issue - The model changes won't be updated in the
      # central payload.
      def nullify_refs(ticket_ids)
        current_account.tickets.where(id: ticket_ids).find_each(batch_size: BATCH_SIZE) do |ticket|
          ticket.update(status_page_ref_id: nil)
        end
      end
    end
  end
end
