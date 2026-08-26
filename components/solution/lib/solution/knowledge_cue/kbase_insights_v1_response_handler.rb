# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class KbaseInsightsV1ResponseHandler
      def initialize(ml_response:, params:)
        @params = params
        @ml_response = ml_response
      end

      def call
        case @params[:path]
        when :suggested_cues
          suggested_cues_response
        when :assigned_cues
          assigned_cues_response
        else
          cue_details_response
        end
      end

      private

      def suggested_cues_response
        cue_obj = Solution::KnowledgeCue::SuggestedCuesList.new(@ml_response, {page: @params[:page_number]})
        Solution::KnowledgeCues::ItemBlueprint.render_as_hash(cue_obj, { view: :suggested_cues_list })
      end

      def assigned_cues_response
        cue_obj = Solution::KnowledgeCue::AssignedCuesList.new(@ml_response, {page: @params[:page_number]})
        Solution::KnowledgeCues::ItemBlueprint.render_as_hash(cue_obj, { view: :assigned_cues_list })
      end

      def cue_details_response
        view = @params[:only_keywords] ? :cue_keywords : :cue_details
        cue_obj = Solution::KnowledgeCue::CueDetails.new(@ml_response)
        Solution::KnowledgeCues::ItemBlueprint.render_as_hash(cue_obj, { view: view, root: :knowledge_cue })
      end
    end
  end
end
