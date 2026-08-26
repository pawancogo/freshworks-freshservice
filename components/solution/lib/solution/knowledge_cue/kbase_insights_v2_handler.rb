# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class KbaseInsightsV2Handler
      include Solution::KnowledgeCue::Constants

      HANDLERS = {
        suggested_cues: SUGGESTED_CUES[:v2],
        assigned_cues: ASSIGNED_CUES[:v2],
        suggested_cue_details: SUGGESTED_CUE_DETAILS[:v2],
        assigned_cue_details: ASSIGNED_CUE_DETAILS[:v2],
        feedback: FEEDBACK[:v2],
        cue_assign: CUE_ASSIGN[:v2]
      }.with_indifferent_access

      LIMIT = 10
      DEFAULT_PAGE = 1
      MAX_GROUP = 700

      def initialize(params:)
        @params = params
      end

      def call
        get_request? ? v2_response : ml_response
      end

      private

      def v2_response
        Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: ml_response.deep_symbolize_keys!, params: @params).call
      end

      def ml_response
        @_response ||= MlService::Client.new(params: freddy_params).execute
      end

      def freddy_params
        {
          method: @params[:method],
          url: url,
          headers: headers,
          body: @params[:body]
        }
      end

      def url
        pagination_required? ? paginated_url : HANDLERS[@params[:path]] % {cue_id: @params[:cue_id]}
      end

      def headers
        {
          'account-id': Account.current.id
        }
      end

      def pagination_required?
        @params[:path].in?([:suggested_cues, :assigned_cues])
      end

      def cue_details?
        @params[:path].in?([:suggested_cue_details, :assigned_cue_details])
      end

      def paginated_url
        "#{HANDLERS[@params[:path]] % {page: page, limit: LIMIT}}#{group_ids_query_param}"
      end

      def page
        @params[:page] || DEFAULT_PAGE
      end

      def group_ids_query_param
        "&group_ids=#{ group_ids.presence || '0' }"
      end

      def group_ids
        @group_ids = User.current.accessible_groups(:manage_tickets)
        ( @group_ids || [] ).uniq.first(MAX_GROUP).join(',')
      end

      def get_request?
        @params[:method].eql?(:GET)
      end
    end
  end
end
