# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class FormFallbackIntent < FormFallbackBaseIntent
        FORM_FALLBACK_HANDLER = {
          'PARTIAL' => FormFallbackPartialIntent,
          'COMPLEX' => FormFallbackComplexIntent
        }.with_indifferent_access

        def call
          FORM_FALLBACK_HANDLER[service_item_data[:form_completion_type]].new(params: @params).call
        end
      end
    end
  end
end
