# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class CueAssign
      include Solution::KnowledgeCue::Constants

      def initialize(params:)
        @params = params
        @ticket = @params[:ticket]
      end

      def call
        Solution::KnowledgeCue::VersionHandler.new(params: cue_details_params).call
      end

      private

      def cue_details_params
        {
          method: :POST,
          path: :cue_assign,
          cue_id: @params[:id],
          body: body_params
        }
      end

      def body_params
        Account.current.kbase_insights_v2? ? v2_params : v1_params
      end

      def v2_params
        {
          ticket_id: @ticket.display_id,
          user_id: User.current.id
        }
      end

      def v1_params
        {
          account_id: Account.current.id,
          source_reference: "#{FREDDY_TICKET_IDENTIFIER}#{@ticket.id}",
          source_data: { user_id: User.current.id }
        }
      end
    end
  end
end
