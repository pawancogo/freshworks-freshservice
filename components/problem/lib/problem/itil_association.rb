# frozen_string_literal: true
module Problem
  module ItilAssociation
    class Handler < Itil::AssociationBaseHandler
      include Itil::ModuleMappingsHelper::TicketAssociations
      include Itil::ModuleMappingsHelper::ChangeAssociations

      def link_helpdesk_tickets(item, ticket_ids)
        build_tickets_multi_association(item, ticket_ids)
      end

      def unlink_helpdesk_tickets(item, ticket_ids)
        remove_tickets_multi_association(item, ticket_ids)
      end

      def link_itil_changes(item, change_ids)
        build_changes_multi_association(item, change_ids, 'primary')
      end

      def unlink_itil_changes(item, change_ids)
        remove_changes_multi_association(item, change_ids, 'primary')
      end
    end

    class Validator < Itil::AssociationBaseValidator
      def get_permitted_items
        Account.current.problems.exclude_archived_ws.permissible(@current_user).where(where_cond)
      end
    end
  end
end
