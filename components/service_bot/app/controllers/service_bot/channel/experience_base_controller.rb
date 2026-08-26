# frozen_string_literal: true
module ServiceBot
  module Channel
    class ExperienceBaseController < ServiceBot::ApplicationController
      include ::ServiceBot::Auth
      prepend_before_action :auth_check, :log_request # last executes first
      skip_before_action :set_current_account, :check_privilege, :ensure_proper_protocol,
                         :check_day_pass_usage_with_user_time_zone, :check_session,
                         :set_cache_buster, :verify_authenticity_token,
                         :load_object, :build_object, raise: false
      before_action :valid_user?, :set_time_zone, :set_locale

      SERVICE_BOT_APPS = {
        SLACK: {
          name: :service_bot_slack,
          action_id: -> (params) { params[:action_block][:action_id] },
        },
        MS_TEAMS: {
          name: :msteams,
          action_id: -> (params) { params.dig(:action_block, :payload, :value, :action_id) || params.dig(:action_block, :payload, :value, :data, :action_id) },
        },
        GCHAT: {
          name: :gchat,
          action_id: -> (params) { params[:action_block][:action_id] },
        }
      }.with_indifferent_access

      private

      # Filters that renders or redirects

      def set_locale
        Helpdesk::Utils::LocaleMethods.set_locale
      end

      def log_request
        Rails.logger.debug("Request-Trace-ID: #{request.headers['RequestID']}")
        # render_request_error(:request_id_missing, :unprocessable_entity) unless request.headers['RequestID']
      end

      def valid_user?
        return if channel_user || params.dig(:action_block, :action_id).eql?('app_home_opened')
        head :accepted
      end

      def set_time_zone
        Time.zone = params[:app_users][0][:profile][:timezone]
      rescue => error
        NewRelic::Agent.notice_error("VA - Error in Time zone #{error}")
        super()
      end

      # Filters that renders or redirects

      # rubocop:disable Rails/DynamicFindBy, Cop/CopDisableFinder
      def channel_user
        @_channel_user ||= begin
          user = current_account.users.find_product_user(emails)
          user.make_current if user
        end
      end
      # rubocop:enable Rails/DynamicFindBy, Cop/CopDisableFinder

      def account_id
        @_account_id ||= params[:client][:account_id]
      end

      def profile_unique_id
        @_profile_unique_id ||= params[:app_users].first[:profile][:profile_unique_id]
      end

      # overridden methods - start
      def fetch_shard
        env['SHARD'] = ShardMapping.lookup_with_account_id(account_id)
      end

      def current_account
        @_current_account ||= begin
                                account = Account.fetch_by_id(account_id).make_current
                                account.main_portal.make_current
                                account
                              end
      end

      # overridden methods - end

      def record_not_found(message = nil, exception = nil)
        Rails.logger.info("::::: exception: #{exception} \n #{exception.backtrace}") if exception
        render_base_error(message, :not_found)
      end

      def secondary_email
        @_secondary_email ||= params[:app_users].first.dig(:profile, :secondary_email)
      end

      def product_email
        @_product_email ||= params[:app_users].first.dig(:email)
      end

      def emails
        if current_account.mee_use_product_email_for_channel_auth?
          [product_email, profile_unique_id, secondary_email].compact
        else
          [profile_unique_id, secondary_email].compact
        end
      end
    end
  end
end
