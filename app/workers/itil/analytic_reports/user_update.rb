# frozen_string_literal: true
module Itil
  module AnalyticReports
    class UserUpdate < BaseWorker
      include Itil::AnalyticReports::AuthHelper

      sidekiq_options queue: :analytic_reports, retry: 3, dead: true, failures: :exhausted

      def perform(args)
        system_user = Account.current.system_user_from_cache
        updated_user_id = args[:updated_user]
        @current_user_id = args[:user_id] || system_user.id
        @current_user_email = args[:user_email] || system_user.email
        @user = User.find_by(id: updated_user_id)
        update_user
      end

      private

      def update_user
        begin
          auth_token = get_user_update_token
          endpoint = USER_UPDATE_URL
          body_vals = body.to_json
          resp = HTTParty.post(endpoint, {
            headers: { 'Content-Type' => 'application/json',
                       'auth' => auth_token,
                       'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name')
            },
            body: body_vals,
            timeout: 60
          })
          raise StandardError, "[FV-USER-UPDATE] User with id: #{@user&.id} and account_id: #{Account.current&.id} update failed with response #{resp.inspect}" unless resp.success?
          Rails.logger.info "[FV-USER-UPDATE] User with id: #{@user.id} and account_id: #{Account.current&.id} updated successfully with payload #{body_vals}"
        rescue => error
          Rails.logger.error "[FV-USER-UPDATE] User Update for account_id: #{Account.current&.id} failed due to #{error.message} with #{error.backtrace}"
          raise error
        end
      end

      def body
        {
          email: @user.email,
          tenantId: Account.current&.id,
          timezone: ActiveSupport::TimeZone::MAPPING[@user.time_zone],
          language: @user.language,
          firstName: @user.first_name,
          lastName: @user.last_name,
          parentUserId: @user.id,
          timeFormat: @user.time_format.to_i,
          roleConfig: roles_payload
        }
      end

      def roles_payload
        return construct_roles_payload(@user) if @user.roles.pluck(:report_privileges).present?
        module_privileges = report_modules.index_with { PRIVILEGE_VALUE_MAP[0] }
        curated_reports = Account.current.curated_reports_v2? ? curated_reports_mapping_v2.deep_dup : (CURATED_REPORTS_MAPPING_V1 + curated_reports_mapping_v2).map(&:deep_dup)

        # Evaluate dynamic privileges for "Employee Satisfaction"
        if Account.current.csat_survey_serv?
          curated_reports = curated_reports.map do |cr|
            cr[:user_level_privileges] = [:analytics_view_survey_responses] if cr[:report_name] == 'Employee Satisfaction'
            cr
          end
        end

        curated_reports = curated_reports.map { |cr| cr[:report_name] }.uniq
        result = {
          global: PRIVILEGE_VALUE_MAP[0],
          module: module_privileges,
          curatedRestrictions: curated_reports,
          hasAdminAccess: @user&.is_account_admin?
        }
        result[:insightsFeatureConfig] = insights_settings_config(@user) if Account.current&.mee_insights_settings?
        result
      end

      def get_user_update_token
        JWT.encode({
                     tenantId: Account.current&.id,
                     userId: @current_user_id,
                     email: @current_user_email
                   },
                   WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
      end

    end
  end
end
