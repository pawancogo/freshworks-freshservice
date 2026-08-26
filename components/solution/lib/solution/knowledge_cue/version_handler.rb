# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class VersionHandler
      ACTION_HANDLERS = {
        v1: Solution::KnowledgeCue::KbaseInsightsV1Handler,
        v2: Solution::KnowledgeCue::KbaseInsightsV2Handler
      }.with_indifferent_access

      def initialize(params:)
        @params = params
      end

      def call
        raise StandardError.new(:kbase_insights_v2_not_supported) if api_version.blank?
        api_version.new(params: @params).call
      end

      private

      def api_version
        if Account.current.kbase_insights_temp_flag_enabled?
          return ACTION_HANDLERS[:v2] if Account.current.kbase_insights_v2?
          return ACTION_HANDLERS[:v1] if Account.current.legacy_kb_insights?
        else
          freddy_insights_enabled_without_legacy_kb? ? ACTION_HANDLERS[:v2] : ACTION_HANDLERS[:v1]
        end
      end
      def freddy_insights_enabled_without_legacy_kb?
        Account.current.freddy_insights_enabled? && !Account.current.legacy_kb_insights?
      end
    end
  end
end
