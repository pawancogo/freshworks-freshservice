# frozen_string_literal: true
module Ticket
  module ItilAssociation
    class Handler < Itil::AssociationBaseHandler
      include Itil::ModuleMappingsHelper::ChangeAssociations
      include Itil::ModuleMappingsHelper::ChangeCauseAssociations
      include Itil::ModuleMappingsHelper::ProblemAssociations
      include Itil::ModuleMappingsHelper::JourneyRequestAssociations

      def link_itil_changes(item, change_ids)
        build_changes_multi_association(item, change_ids, 'secondary')
      end

      def unlink_itil_changes(item, change_ids)
        remove_changes_multi_association(item, change_ids, 'secondary')
      end

      def link_itil_change_causes(item, change_ids)
        build_change_causes_multi_association(item, change_ids, 'secondary')
      end

      def unlink_itil_change_causes(item, change_ids)
        remove_change_causes_multi_association(item, change_ids, 'secondary')
      end

      def link_itil_problems(item, problem_ids)
        build_problems_multi_association(item, problem_ids)
      end

      def unlink_itil_problems(item, problem_ids)
        remove_problems_multi_association(item, problem_ids)
      end

      # Alias methods for the correct association type mapping
      def link_journeys(item, journey_ids)
        build_journey_requests_multi_association(item, journey_ids)
      end

      def unlink_journeys(item, journey_ids)
        remove_journey_requests_multi_association(item, journey_ids)
      end
    end

    class Validator < Itil::AssociationBaseValidator
      def get_permitted_items
        Account.current.tickets.exclude_archived_ws.permissible(@current_user).where(where_cond)
      end
    end
  end
end
