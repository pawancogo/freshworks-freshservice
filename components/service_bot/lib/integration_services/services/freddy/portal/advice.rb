# frozen_string_literal: true

module IntegrationServices
  module Services
    module Freddy
      module Portal
        class Advice
          include IntegrationServices::Services::Freddy::ContactPropertiesBuilder

          CALLBACK_PATH = '/service_bot/freddy/intent'

          def initialize(input = {})
            @params = input[:params]
            @account = Account.current
            @current_user = User.current
            @portal = ::Portal.current || @account.main_portal_from_cache
            @input_payload = input[:payload] || {}
          end

          def call
            return if query_text.blank?
            http_call
          end

          private

          def http_call
            VirtualAgent::FreddyProxy.new(
              request_method: :post,
              url: url,
              headers: headers,
              body: payload,
              handler_type: :freddy).call
          end

          def headers
            {
              'authorization' => "Bearer #{::Freddy.jwt_token}",
              'Content-Type' => 'application/json',
              'x-request-id' => Thread.current[:message_uuid],
              'account-id' => @account.id
            }
          end

          def url
            "#{configs[:base_path]}#{configs[:advice_path_v2]}"
          end

          def payload
            @_payload ||= default_payload.deep_merge(@input_payload).to_json
          end

          def default_payload
            {
              account_domain: @account.full_domain,
              product: AppConfig[:app_name],
              account_id: @account.id,
              group_id: @portal.id,
              query_text_locale: :en,
              user_locale: Helpdesk::Utils::LocaleMethods.set_locale,
              channel_type: :chat,
              channel_product: @params[:channel_type],
              channel_context: channel_context,
              contact_properties: build_contact_properties(@current_user),
              testing_mode: testing_mode
            }
          end

          def testing_mode
            testing_config_service.testing_mode_enabled?
          end

          def testing_config_service
            @testing_config_service ||= ::ServiceBot::Services::TestingConfigService.new(
              params: {channel_type: @params[:channel_type], workspace_id: nil}
            )
          end

          def channel_context
            {
              user_email: @current_user.email,
              account_id: @account.id,
              request_id: @params[:request_id],
              portal_id: @portal.id,
              fs_request_id: Thread.current[:message_uuid],
              user_id: @current_user.id,
              timezone: user_timezone,
            }
          end

          def configs
            MlServiceConfig[:freddy_advice]
          end

          def query_text
            @params.dig(:message, 0, :content, :markdown_text)
          end

          def user_timezone
            Time.use_zone(@current_user.time_zone) do
              Time.zone.now.formatted_offset
            end
          end
        end
      end
    end
  end
end
