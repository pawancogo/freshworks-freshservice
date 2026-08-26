# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module SrReviewHelper
      include FreddyCallbackHandlers::SrPartialFormFillHelper

      delegate :valid?, to: :validator

      def label_value_map
        validator.valid_label_field_values
      end

      def send_feedback
        ServiceBot::Freddy::Feedback::ValidationFailure.new(
          trace_id: nil,
          params: @params
        ).call
      end

      def template_params
        { label_value_map: label_value_map, has_fields: fields?, item_name: item.name }.with_indifferent_access
      end

      def fields?
        @params[:responses].first[:intent_meta][:fields].any?
      end
    end
  end
end
