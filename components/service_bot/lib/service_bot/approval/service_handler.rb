# frozen_string_literal: true
module ServiceBot
  module Approval
    class ServiceHandler
      def initialize(approval_id: nil, approvable: nil, options: {})
        @approvable = approvable
        @approval_id = approval_id
        @options = { page: 1, per_page: 8 }.merge(options)
      end

      def approval(scopes: approval_scopes)
        response = handle_approval_request({ scopes: scopes }, :filter_single_approval, { include_fields: include_fields }).response
        response[:approval].present? ? ::Approval::Record::Base.call(response: response[:approval]) : nil
      end

      def itildesk_approval(scopes: itildesk_approval_scopes)
        all_approvals = Account.current.approvals
        all_approvals = scopes.reduce(all_approvals) do |approvals, (scope_key, scope_args)|
          approvals.send(scope_key, *scope_args)
        end
        all_approvals.by_service_id_or_id(id: @approval_id).first
      end

      def pending_approvals_with_meta(scopes: pending_scopes)
        params = { scopes: scopes, paginate_params: paginate_params }
        response = handle_approval_request(params, :filter_multiple_approvals).response
        {
          approvals: ::Approval::Record::List.call(response: response[:approvals] || []),
          meta: response[:meta] || {}
        }
      end

      def level_specific_approvals
        params = { scopes: approval_level_scopes, paginate_params: paginate_params }
        response = handle_approval_request(params, :filter_multiple_approvals, { include_fields: include_fields }).response
        ::Approval::Record::List.call(response: response[:approvals] || [])
      end

      def group_specific_approvals
        params = { scopes: group_scopes, paginate_params: paginate_params }
        response = handle_approval_request(params, :filter_multiple_approvals, { include_fields: include_fields }).response
        ::Approval::Record::List.call(response: response[:approvals] || [])
      end

      private

      def handle_approval_request(params, action, options = {})
        ::Approval::ApprovalActionService.call(params: params, action: action, options: options)
      end

      def itildesk_approval_scopes
        [
          [:itil_and_archived_approvals, [User.current.id]]
        ]
      end

      def approval_scopes
        [
          { name: 'itil_and_archived_approvals', arguments: { user_id: User.current.id } },
          { name: 'by_product_id_or_id', arguments: { id: @approval_id } }
        ]
      end

      def pending_scopes
        [
          { name: 'itil_approvals', arguments: { user_id: User.current.id } },
          { name: 'newest', arguments: {} }
        ]
      end

      def approval_level_scopes
        [
          { name: 'nth_level_approvals', arguments: { approvable_id: @approvable.id, approvable_type: @approvable.class.to_s, level_id: @options[:level] } },
          { name: 'active_approvals', arguments: {} },
          { name: 'newest', arguments: {} }
        ]
      end

      def group_scopes
        [
          { name: 'approvals_in_group', arguments: { approval_group_id: @options[:group_id] } },
          { name: 'active_approvals', arguments: {} },
          { name: 'newest', arguments: {} }
        ]
      end

      def paginate_params
        @options.slice(:page, :per_page)
      end

      def include_fields
        %i(approval_chain approval_group)
      end
    end
  end
end
