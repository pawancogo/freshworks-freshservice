# frozen_string_literal: true

module ServiceBot
  module Portal
    module Builders
      class FeedbackBuilder
        def initialize(params:, template_params:)
          @params = params.with_indifferent_access
          @template_params = template_params
        end

        def build
          return { feedback: { enabled: false } } unless @template_params&.key?(:feedback)
          { feedback: { actions: feedback_actions } }
        end

        private

        def feedback_actions
          case @template_params[:feedback]
          when :feedback_and_raise_ticket, :feedback_only
            thumbs_action_payload
          when :raise_ticket_only
            []
          else
            []
          end
        end

        def thumbs_action_payload
          @thumbs_actions ||= [
            ServiceBot::Portal::Builders::ThumbsUpActionBuilder.new(params: params_with_button_payload).build,
            ServiceBot::Portal::Builders::ThumbsDownActionBuilder.new(params: params_with_button_payload).build
          ]
        end

        def params_with_button_payload
          @params_with_button_payload ||= @params.merge(feedback_button_payload: extract_feedback_button_payload)
        end

        def extract_feedback_button_payload
          payload = button_option_contents.first&.dig(:payload)
          payload.presence || {}
        end

        def button_option_contents
          reply_contents = @params[:reply_contents]
          return [] if reply_contents.blank?

          button_options = Array(reply_contents).find { |r| r[:type].to_s == 'button_options' }
          return [] if button_options.blank?

          sections = button_options.dig(:data, :sections)
          return [] if sections.blank?

          first_section = sections.first
          first_section[:contents] || []
        end
      end
    end
  end
end
