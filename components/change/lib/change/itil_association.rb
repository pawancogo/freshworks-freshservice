# frozen_string_literal: true
module Change
  module ItilAssociation
    class Handler < Itil::AssociationBaseHandler
      include Itil::ModuleMappingsHelper::TicketAssociations
      include Itil::ModuleMappingsHelper::TicketCauseAssociations
      include Itil::ModuleMappingsHelper::ProblemAssociations

      def link_helpdesk_tickets(item, ticket_ids)
        build_tickets_multi_association(item, ticket_ids)
      end

      def unlink_helpdesk_tickets(item, ticket_ids)
        remove_tickets_multi_association(item, ticket_ids)
      end

      def link_helpdesk_ticket_causes(item, ticket_ids)
        build_tickets_caused_multi_association(item, ticket_ids)
      end

      def unlink_helpdesk_ticket_causes(item, ticket_ids)
        remove_tickets_caused_multi_association(item, ticket_ids)
      end

      def link_itil_problems(item, problem_ids)
        build_problems_multi_association(item, problem_ids)
      end

      def unlink_itil_problems(item, problem_ids)
        remove_problems_multi_association(item, problem_ids)
      end
    end

    class Validator < Itil::AssociationBaseValidator
      def get_permitted_items
        Account.current.itil_changes.exclude_archived_ws.permissible(@current_user).where(where_cond)
      end
    end
  end
end
