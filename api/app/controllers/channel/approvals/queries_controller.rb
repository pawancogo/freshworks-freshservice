# frozen_string_literal: true

module Channel
  module Approvals
    class QueriesController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Itil::ApprovalHelperMethods
      skip_before_action :load_object, only: %i[acl_query]
      skip_before_action :after_load_object, only: %i[acl_query]

      def acl_query
        query = get_accessible_approvals_query(params)
        render_data({query: query})
      end
    end
  end
end
