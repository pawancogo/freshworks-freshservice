# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module SrFormStatus
      def params_with_form_fill_status
        @params.deep_dup.tap do |params|
          params[:responses].first[:intent_meta] = params[:responses].first[:intent_meta].merge(status: :INVALID)
        end
      end

      def intent_meta
        @_intent_meta ||= @params[:responses].first[:intent_meta]
      end
    end
  end
end
