# frozen_string_literal: true
module Ocs
  module Channel
    module DmScopePreview
      module Message
        class TicketCreated < DmScope::Message::TicketCreated
          def template_builder
            PreviewTemplateParamsBuilder
          end

          private

          def template_params_args
            super.tap do |args|
              args[:performer_name] = payload[:user_name] || User.current.name
            end
          end
        end
      end
    end
  end
end
