# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class KbaseInsightsV1Handler
      include Solution::KnowledgeCue::Constants
      include Solution::KnowledgeCue::ResponseHelper

      HANDLERS = {
        suggested_cues: SUGGESTED_CUES[:v1],
        assigned_cues: ASSIGNED_CUES[:v1],
        suggested_cue_details: SUGGESTED_CUE_DETAILS[:v1],
        assigned_cue_details: ASSIGNED_CUE_DETAILS[:v1],
        feedback: FEEDBACK[:v1],
        cue_assign: CUE_ASSIGN[:v1]
      }.with_indifferent_access

      def initialize(params:)
        @params = params
      end

      def call
        get_request? ? v1_response : ml_response
      end

      private

      def ml_response
        @_response ||= MlService::Client.new(params: freddy_params).execute
      end

      def v1_response
        Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler.new(ml_response: ml_response.deep_symbolize_keys!, params: @params).call
      end

      def freddy_params
        {
          method: @params[:method],
          url: url,
          body: @params[:body]
        }
      end

      def url
        @params[:cue_id] ? ( HANDLERS[@params[:path]] % { cue_id: @params[:cue_id] , account_id: Account.current.id}) : HANDLERS[@params[:path]] % {account_id: Account.current.id}
      end

      def get_request?
        @params[:method].eql?(:GET)
      end
    end
  end
end
