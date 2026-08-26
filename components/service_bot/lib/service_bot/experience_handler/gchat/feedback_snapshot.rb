# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module FeedbackSnapshot
        BODY_KEY = 'GCHAT'

        module_function

        def cache_card_for_feedback_update(template_params:, body:)
          params = indifferent(template_params)
          return unless feedback_thumbs?(params)

          trace_id = params[:trace_id].presence
          return if trace_id.blank?

          gchat_body = extract_gchat_body(body)
          return if gchat_body.blank?

          key = Redis::RedisKeys::GCHAT_FEEDBACK_SNAPSHOT % { account_id: Account.current.id, trace_id: trace_id }
          BaseRedis.set_key_and_expiry(key, gchat_body.to_json, 24.hours)
        end

        def extract_gchat_body(body)
          indifferent(body)[BODY_KEY]
        end

        def feedback_thumbs?(template_params)
          controls = indifferent(template_params)[:feedback_controls]
          controls.is_a?(Hash) && (controls[:show_thumbs_up] || controls[:show_thumbs_down])
        end

        def indifferent(hash)
          hash.respond_to?(:with_indifferent_access) ? hash.with_indifferent_access : {}
        end
      end
    end
  end
end
