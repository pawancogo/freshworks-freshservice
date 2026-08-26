# frozen_string_literal: true
module Solution
  module KnowledgeCue
    class Feedback
      def initialize(params:)
        @params = params
      end

      def call
        Solution::KnowledgeCue::VersionHandler.new(params: feedback_params).call
      end

      private

      def feedback_params
        {
          method: :POST,
          path: :feedback,
          cue_id: @params[:id],
          body: body
        }
      end

      def body
        {
          account_id: Account.current.id,
          user_id: @params[:user_id],
          is_helpful: @params[:is_helpful],
          message: @params[:message]
        }
      end
    end
  end
end
