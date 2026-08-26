# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class KbaseInsightsV2ResponseHandler
      def initialize(ml_response:, params:)
        @params = params
        @ml_response = ml_response
        @meta_information = @ml_response[:meta]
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
        suggested_cues = Solution::KnowledgeCues::ItemBlueprint.render_as_hash(@ml_response, { view: :suggested_cues_list_v2 })
        suggested_cues.merge(meta_information: pagination_meta)
      end

      def assigned_cues_response
        cue_obj = Solution::KnowledgeCue::AssignedCuesList.new(@ml_response)
        assigned_cues = Solution::KnowledgeCues::ItemBlueprint.render_as_hash(cue_obj, { view: :assigned_cues })
        assigned_cues.merge(meta_information: pagination_meta(accessible_items: cue_obj.accessible_items))
      end

      def cue_details_response
        view = @params[:only_keywords] ? :cue_keywords : :cue_details
        cue_obj = Solution::KnowledgeCue::CueDetails.new(@ml_response, @params)
        Solution::KnowledgeCues::ItemBlueprint.render_as_hash(cue_obj, { view: view, root: :knowledge_cue })
      end

      def pagination_meta(accessible_items: nil)
        {
          training_status: @meta_information[:training_status],
          page_number: @meta_information[:page],
          page_size: @meta_information[:limit],
          total_items: accessible_items ? accessible_items.count : @meta_information[:total_records]
        }
      end
    end
  end
end
