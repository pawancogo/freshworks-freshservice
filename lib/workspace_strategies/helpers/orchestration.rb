# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Orchestration
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i(hide_feedback_form).freeze
      end

      # itsm hide_feedback_form - returns false to show feedback form
      def itsm_hide_feedback_form
        false
      end

      # msp hide_feedback_form - returns true to hide feedback form
      def msp_hide_feedback_form
        true
      end
    end
  end
end
