# frozen_string_literal: true

module Channel
  module Iam
    class FreddyController < ::Channel::Iam::UserController
      include Itil::AnalyticReports::AuthHelper
      before_action :validate_feature

      # As of today customer account with max group is ~650. Need to revisit this group id header after beta launch
      MAX_GROUP_IDS = 700

      private

      def validate_feature
        render_error_and_return unless Account.current.freddy_insights_enabled? || Account.current.freddy_copilot_addon?
      end

      def response_headers
        super.tap do |headers|
          headers['x-fw-auth-domain'] = "#{@current_account.full_domain}",
          headers['x-fw-auth-account-id'] = "#{@current_account.id}",
          headers['x-fw-auth-user-id'] = "#{@current_user.id}"
          headers['x-fw-auth-group-id'] = "#{group_id}"
          headers['x-fw-auth-workspace-id'] = "#{workspace_id}"
          headers['x-fid-authorization'] = AuthHelper.freshid_token(request.headers)
          headers['x-filters'] = %w(x-fw-auth-account-id x-fw-auth-group-id x-fw-auth-user-id)
          headers['addons'] = freddy_header if @current_account.freddy_copilot_addon? || @current_account.freddy_insights_feature?
          # This header is to aggregate insights based on 'group' property in AI platform.
          # This is a temporary hack for 31-July. AI platform to come up with long term plan.
          headers['collapse_by'] = 'aggregate'
          # Headers for Jeeves integration
          analytics_token_payload = token_payload(@current_user).except('iat', 'exp', 'sessionExpiration', 'tenantId', 'userId')
          analytics_token_payload = analytics_token_payload.transform_keys { |key| (key == 'pii_mode') ? 'pii-mode' : key }
          headers.merge!(analytics_token_payload)
          headers
        end
      end

      def group_id
        group_ids = @current_user.accessible_groups(:manage_tickets)
        (group_ids || []).uniq.first(MAX_GROUP_IDS).join(',')
      end

      def workspace_id
        @current_user.workspace_ids.join(',')
      end

      def freddy_header
        if @current_account.freddy_copilot_exception?
          'copilot,insights'
        else
          header = []
          header << 'copilot' if @current_user.privilege?(:freddy_co_pilot)
          header << 'insights' if @current_user.privilege?(:ai_freddy_insights)
          header.join(',')
        end
      end
    end
  end
end
