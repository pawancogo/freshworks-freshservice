# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module GlobalSearch
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[is_rendering_allowed].freeze
      end

      def msp_is_rendering_allowed
        true
      end

      def itsm_is_rendering_allowed
        false
      end
    end
  end
end
