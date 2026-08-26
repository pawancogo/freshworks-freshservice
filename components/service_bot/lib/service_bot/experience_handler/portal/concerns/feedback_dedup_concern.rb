# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      module Concerns
        module FeedbackDedupConcern
          extend ActiveSupport::Concern

          FEEDBACK_EXPIRY = 1.day.to_i

          private

          def a3_feedback_already_sent?
            BaseRedis.key_exists?(a3_feedback_key)
          end

          def mark_a3_feedback_sent!
            BaseRedis.set_key_and_expiry(a3_feedback_key, 1, FEEDBACK_EXPIRY)
          end

          def a3_feedback_key
            @a3_feedback_key ||= Redis::RedisKeys::A3_FEEDBACK_SENT % {
              account_id: @account.id,
              conversation_id: @params.dig(:metadata, :conversation_id),
              user_id: User.current.id,
              channel_type: @params[:channel_type].to_s.downcase,
              uuid: @params.dig(:data, :uuid) || 'none'
            }
          end
        end
      end
    end
  end
end
