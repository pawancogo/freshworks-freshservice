# frozen_string_literal: true

# Approval Delegation API Helper (Support Portal V2)
#
# Provides helper methods for the logged-in user's approval delegation via the
# support-portal v2 private API used in request specs (type: :request). The
# endpoint acts on the +current_user+'s delegation and is the API backing the
# support-portal "Delegate Approvals" profile flow
# (+ESM/new_support_portal/profile_edit+).
#
# API Base Path: /support/v2/profile/approval_delegation
# Controller:    Support::V2::ApprovalDelegationController
#
# Endpoints covered:
#   GET    /support/v2/profile/approval_delegation  - Show current user's delegation
#   POST   /support/v2/profile/approval_delegation  - Create delegation for current user
#   PUT    /support/v2/profile/approval_delegation  - Update existing delegation
#   DELETE /support/v2/profile/approval_delegation  - Delete delegation
#
# Prerequisites:
#   * The feature +:delegate_approvals+ must be enabled on +Account.current+
#     (exposed through +Support::PortalFeatures.list+).
#   * The caller must authenticate as the delegator via a portal cookie.
#     Callers should supply +HTTP_COOKIE+ (e.g. +generate_cookie(user)+) and
#     +HTTP_X_REQUESTED_WITH => 'XMLHttpRequest'+ in +headers+.
#
# Usage:
#   include Integration::Portal::ApprovalDelegationApiHelper
#
#   create_approval_delegation(
#     delegatee_id: another_user.id,
#     start_date:   1.hour.from_now.iso8601,
#     notes:        'OOO',
#     headers:      requester_portal_headers
#   )
module Integration
  module Portal
    module ApprovalDelegationApiHelper
      include Integration::BaseApiHelper

      RESOURCE_PATH = '/support/v2/profile/approval_delegation'

      # Fetch the current user's approval delegation (if any).
      #
      # @param headers [Hash] HTTP headers (must authenticate the delegator)
      # @return [Hash, nil] Parsed JSON response body
      def show_approval_delegation(headers: {})
        get RESOURCE_PATH, headers: headers
        parse_response_body
      end

      # Create a new approval delegation for the current user.
      #
      # @param delegatee_id [Integer] User ID of the delegatee (required)
      # @param start_date [String, Time] Delegation start timestamp (required)
      # @param end_date [String, Time, nil] Delegation end timestamp
      # @param notes [String, nil] Optional notes
      # @param headers [Hash] HTTP headers (must authenticate the delegator)
      # @return [Hash, nil] Parsed JSON response body
      def create_approval_delegation(delegatee_id:, start_date:, end_date: nil, notes: nil, headers: {})
        body = {
          approval_delegation: compact_params(delegatee_id: delegatee_id, start_date: start_date,
                                              end_date: end_date, notes: notes)
        }
        post RESOURCE_PATH, params: body.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Update the current user's existing approval delegation.
      #
      # @param headers [Hash] HTTP headers (must authenticate the delegator)
      # @param attrs [Hash] Attributes to update (e.g. +:notes+, +:end_date+)
      # @return [Hash, nil] Parsed JSON response body
      def update_approval_delegation(headers: {}, **attrs)
        body = { approval_delegation: compact_params(**attrs) }
        put RESOURCE_PATH, params: body.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Delete (turn off) the current user's approval delegation.
      #
      # @param headers [Hash] HTTP headers (must authenticate the delegator)
      # @return [nil]
      def delete_approval_delegation(headers: {})
        delete RESOURCE_PATH, headers: headers
        parse_response_body
      end
    end
  end
end
