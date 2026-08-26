# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class CuesList
      def initialize(params:)
        @params = params
      end

      HANDLERS = {
        suggested: :suggested_cues,
        assigned: :assigned_cues
      }.with_indifferent_access

      def call
        Solution::KnowledgeCue::VersionHandler.new(params: cues_params).call
      end

      private

      def cues_params
        {
          method: :GET,
          path: HANDLERS[@params[:action]],
          page: @params[:page]
        }
      end
    end
  end
end
