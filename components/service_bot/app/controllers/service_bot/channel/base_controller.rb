# frozen_string_literal: true

module ServiceBot
  module Channel
    class BaseController < ServiceBot::ApplicationController
      include ::ServiceBot::Auth
      prepend_before_action :auth_check, :log_request # last executes first
      skip_before_action :set_current_account, :check_privilege, :ensure_proper_protocol,
                         :check_day_pass_usage_with_user_time_zone, :check_session,
                         :set_cache_buster, :verify_authenticity_token,
                         :load_object, :build_object, raise: false
      before_action :valid_user?, :va_testing_access_valid?, unless: :skip_user_verification?
      before_action :valid_msp?

      before_action :set_time_zone, :track_metrics, :set_locale

      SERVICE_BOT_APPS = {
        SLACK: {
          name: :service_bot_slack,
          skip_msp_check: -> (params) { Account.current.esm_or_not_msp? || params[:event].in?(%w[MESSAGE_DELIVERED MESSAGE_FAILURE]) },
          skip_user_verification: -> (params) { params[:event].in?(%w[MESSAGE_DELIVERED MESSAGE_FAILURE group_bot_added MESSAGE_UPDATED]) },
          sync_email: -> { false },
          set_locale: -> { true },
          events: {
            MESSAGE_RECEIVED: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived
            },
            USER_APP_CONNECTED: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::UserAppConnected
            },
            APP_MENTION: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::AppMention
            },
            WORKSPACE_APP_DISCONNECTED: {
              handler: ServiceBot::EventHandlers::WorkspaceAppDisconnected
            },
            MESSAGE_DELIVERED: {
              handler: ServiceBot::EventHandlers::MessageDelivered
            },
            MESSAGE_FAILURE: {
              handler: ServiceBot::EventHandlers::MessageFailure
            }
          }
        },
        MS_TEAMS: {
          name: :msteams,
          skip_msp_check: -> (_params) { true },
          skip_user_verification: -> (params) { params[:event].in?(%w[WORKSPACE_APP_CONNECTED GROUP_DELETED WORKSPACE_APP_DISCONNECTED WORKSPACE_APP_UPGRADED GROUP_PARENT_DELETED MESSAGE_DELIVERED MESSAGE_FAILURE GROUP_PARENT_BOT_ADDED]) },
          sync_email: -> { Account.current.installed_app_data(:msteams) && VirtualAgent::App.new(name: :msteams).version.blank? },
          set_locale: -> { true },
          events: {
            WORKSPACE_APP_CONNECTED: {
              handler: ServiceBot::Msteams::WorkspaceAppConnected
            },
            MESSAGE_RECEIVED: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived
            },
            WORKSPACE_APP_DISCONNECTED: {
              handler: ServiceBot::EventHandlers::WorkspaceAppDisconnected
            },
            GROUP_DELETED: {
              handler: ServiceBot::EventHandlers::Msteams::GroupDeleted
            },
            GROUP_PARENT_DELETED: {
              handler: ServiceBot::EventHandlers::Msteams::GroupParentDeleted
            },
            WORKSPACE_APP_UPGRADED: {
              handler: ServiceBot::Msteams::WorkspaceAppConnected
            },
            MESSAGE_DELIVERED: {
              handler: ServiceBot::EventHandlers::Msteams::MessageDelivered
            },
            MESSAGE_FAILURE: {
              handler: ServiceBot::EventHandlers::Msteams::MessageFailure
            }
          }
        },
        ZOOM: {
          name: :zoom,
          skip_msp_check: -> (_params) { true },
          skip_user_verification: -> (params) { params[:event].eql?('WORKSPACE_APP_DISCONNECTED') || params[:event].eql?('WORKSPACE_APP_CONNECTED') },
          sync_email: -> { false },
          set_locale: -> { false },
          events: {
            WORKSPACE_APP_CONNECTED: {
              handler: Communication::Channels::Zoom::EventHandlers::WorkspaceAppConnected
            },
            WORKSPACE_APP_DISCONNECTED: {
              handler: Communication::Channels::Zoom::EventHandlers::WorkspaceAppDisconnected
            },
            WORKSPACE_APP_UPGRADED: {
              handler: Communication::Channels::Zoom::EventHandlers::WorkspaceAppUpgraded
            },
            MEETING_STARTED: {
              handler: Communication::Channels::Zoom::EventHandlers::MeetingEvents
            },
            MEETING_ENDED: {
              handler: Communication::Channels::Zoom::EventHandlers::MeetingEvents
            },
            RECORDING_AVAILABLE: {
              handler: Communication::Channels::Zoom::EventHandlers::RecordingAvailable
            }
          }
        },
        GCHAT: {
          name: :service_bot_gchat,
          skip_msp_check: -> (_params) { true },
          skip_user_verification: -> (params) { params[:event].in?(%w[MESSAGE_DELIVERED MESSAGE_FAILURE WORKSPACE_APP_DISCONNECTED WORKSPACE_APP_CONNECTED WORKSPACE_APP_UPGRADED]) },
          sync_email: -> { false },
          set_locale: -> { true },
          events: {
            WORKSPACE_APP_CONNECTED: {
              handler: ServiceBot::Gchat::WorkspaceAppConnected
            },
            WORKSPACE_APP_UPGRADED: {
              handler: ServiceBot::Gchat::WorkspaceAppConnected
            },
            MESSAGE_RECEIVED: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived
            },
            USER_APP_CONNECTED: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::UserAppConnected
            },
            APP_MENTION: {
              handler: IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::AppMention
            },
            WORKSPACE_APP_DISCONNECTED: {
              handler: ServiceBot::EventHandlers::WorkspaceAppDisconnected
            },
            MESSAGE_DELIVERED: {
              handler: ServiceBot::EventHandlers::Gchat::MessageDelivered
            },
            MESSAGE_FAILURE: {
              handler: ServiceBot::EventHandlers::MessageFailure
            }
          }
        }
      }.with_indifferent_access

      SERVICE_BOT_APPS[:SLACK][:events].default = {
        handler: ServiceBot::Message::Default
      }

      SERVICE_BOT_APPS[:MS_TEAMS][:events].default = {
        handler: ServiceBot::Message::Default
      }

      SERVICE_BOT_APPS[:GCHAT][:events].default = {
        handler: ServiceBot::Message::Default
      }

      private

      # Filters that renders or redirects
      def valid_user?
        return if channel_user
        post_unknown_user_message_to_channel
        head :accepted
      end

      def log_request
        Rails.logger.debug("Request-Trace-ID: #{request.headers['RequestID']}")
        # render_request_error(:request_id_missing, :unprocessable_entity) unless request.headers['RequestID']
      end

      def set_time_zone
        Time.zone = params[:app_users][0][:profile][:timezone]
      rescue => error
        NewRelic::Agent.notice_error("VA - Error in Time zone #{error}")
        super()
      end

      def va_testing_access_valid?
        return if va_testing_access_validator.valid?
        notify_user_not_in_testing_group
        head :accepted
      end

      def skip_user_verification?
        SERVICE_BOT_APPS[params[:channel_type]][:skip_user_verification].call(params)
      end

      def gchat_channel?
        params[:channel_type].to_s == 'GCHAT'
      end

      def va_testing_access_validator
        @va_testing_access_validator ||= ServiceBot::Validators::VaTestingAccessValidator.new(params)
      end

      def notify_user_not_in_testing_group
        error_message = I18n.t(::ServiceBot::ChannelConstants::ERRORS[params[:channel_type]][:test_mode_access_denied], user_name: channel_user.first_name)
        notify_channel_async(message: error_message)
      end

      # rubocop:disable Cop/CopDisableFinder
      def channel_user
        @_channel_user ||= begin
                             user = current_account.users.find_product_user(emails)
                             user.make_current if user
                           end
      end

      # rubocop:enable Rails/DynamicFindBy, Cop/CopDisableFinder

      # skipping this check for msteams to support static actions for lower plans/msp accounts
      def valid_msp?
        return if SERVICE_BOT_APPS[params[:channel_type]][:skip_msp_check].call(params)
        notify_channel_async(message: I18n.t(::ServiceBot::ChannelConstants::ERRORS[params[:channel_type]][user_check?]))
        head :accepted
      end

      # Filters that renders or redirects

      def event
        @_event ||= SERVICE_BOT_APPS[params[:channel_type]][:events][params[:event]]
      end

      def profile_unique_id
        @_profile_unique_id ||= user_meta.dig(:profile, :profile_unique_id)
      end

      def user_meta
        params[:actor_user] || params[:app_users].first
      end

      def user_check?
        User.current.agent? ? :va_not_configured : :not_supported
      end

      def track_metrics
        VirtualAgent::Metrics.new(type: params[:event], params: params, source: params[:channel_type].downcase).call
      end

      def post_unknown_user_message_to_channel
        notify_channel_async(message: I18n.t(::ServiceBot::ChannelConstants::ERRORS[params[:channel_type]]&.dig(:unknown_user), host: Account.current.full_url))
        sync_email
      end

      # sync email for msteams v1 users, when user not found in freshservice
      def sync_email
        return unless channel_user.blank? && SERVICE_BOT_APPS[params[:channel_type]][:sync_email].call
        notify_channel_async(message: I18n.t(::ServiceBot::ChannelConstants::ERRORS[params[:channel_type]][:try_again]), handler: :sync_email)
      end

      def notify_channel_async(message:, handler: nil)
        SidekiqWorker.enqueue(::ServiceBot::Message::NotificationsWorker,
                              params.merge(user_email: profile_unique_id, message: message, handler: handler))
      end

      def set_locale
        Helpdesk::Utils::LocaleMethods.set_locale if SERVICE_BOT_APPS[params[:channel_type]][:set_locale].call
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

      def account_id
        @_account_id ||= params[:client][:account_id]
      end

      def record_not_found(message = nil, exception = nil)
        Rails.logger.info("::::: exception: #{exception} \n #{exception.backtrace}") if exception
        render_base_error(message, :not_found)
      end

      def installed_application
        @_installed_application ||= Account.current.installed_app_data(SERVICE_BOT_APPS[params[:channel_type]][:name])
      end

      def secondary_email
        user_meta.dig(:profile, :secondary_email)
      end

      def product_email
        @_product_email ||= user_meta[:email]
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
