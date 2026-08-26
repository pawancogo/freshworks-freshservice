# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module SlaPolicy
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[default_workspace_id].freeze
      end

      def msp_default_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_default_workspace_id
        ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end
    end
  end
end
