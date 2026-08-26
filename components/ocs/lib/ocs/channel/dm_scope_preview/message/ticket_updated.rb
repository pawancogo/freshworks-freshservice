# frozen_string_literal: true
module Ocs
  module Channel
    module DmScopePreview
      module Message
        class TicketUpdated < DmScope::Message::TicketUpdated
          private

          def template_builder
            PreviewTemplateParamsBuilder
          end
        end
      end
    end
  end
end
