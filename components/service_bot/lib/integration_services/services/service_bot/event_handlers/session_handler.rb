# frozen_string_literal: true
module IntegrationServices
  module Services
    module ServiceBot
      module EventHandlers
        module SessionHandler
          def handle_session
            return unless handle_session?
            create_session
            push_debit_session_event
          end

          def handle_session?
            !BaseRedis.key_exists?(session_key) && va_enabled?
          end

          def va_enabled?
            Account.current.va_summarize_enabled? || va_enabled_for_support_portal?
          end

          def session_key
            Redis::RedisKeys::VA_SESSION % { account_id: Account.current.id, user_id: User.current.id }
          end

          private

          def va_enabled_for_support_portal?
            @params.dig(:channel_type) == 'support_portal' && Account.current.virtual_agent_portal_enabled?
          end

          def create_session
            BaseRedis.set_key_and_expiry(session_key, SecureRandom.uuid, 1.day)
          end

          def push_debit_session_event
            Rails.logger.info("VA SESSION DEBIT EVENT uuid: #{Thread.current[:message_uuid]} payload: #{central_payload}")
            FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
          end

          def central_payload
            payload = CentralBlueprint.render_as_hash({}, central_blueprint_options)
            payload[:skip_payload_building] = true
            payload.merge!(::UbxVaSessionBlueprint.render_as_hash({}, central_properties))
            payload
          end

          def central_blueprint_options
            action_epoch_time = Time.now.utc
            {
              accept: true,
              payload_type: 'va_bot_session',
              event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
              event_timestamp: action_epoch_time.iso8601(3),
              action_epoch: action_epoch_time.to_f,
              view: :v2
            }
          end

          def central_properties
            {
              view: :central_skeleton,
              identifier: {
                account_id: Account.current.freshid_account_id,
                org_id: Account.current.organisation.try(:org_uid),
                subscription_id: Account.current.subscription_from_cache.ubx_subscription_id,
                type: "VA_BOT_SESSION"
              },
              event_type: "CONSUMED_EVENT",
              consumption_detail: {
                quantity: "1",
                units: "sessions"
              },
              uuid: Thread.current[:message_uuid]
            }
          end

          def advice_payload
            va_enabled? ? payload.merge(metered_session_id: BaseRedis.get_key(session_key)) : payload
          end

          def payload
            raise NotImplementedError, "Each class must implement its own `payload` method."
          end
        end
      end
    end
  end
end
