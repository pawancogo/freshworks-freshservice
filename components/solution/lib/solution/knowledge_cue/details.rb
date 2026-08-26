# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class Details
      def initialize(params:)
        @params = params
      end

      def call
        Solution::KnowledgeCue::VersionHandler.new(params: cue_details_params).call
      end

      private

      def cue_details_params
        {
          method: :GET,
          path: path,
          cue_id: @params[:id]
        }
      end

      def path
        @params[:assigned].eql?('true') ? :assigned_cue_details : :suggested_cue_details
      end
    end
  end
end
