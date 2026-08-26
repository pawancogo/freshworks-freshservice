# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScope
      module Message
        class TicketUpdated < Channel::DmScope::Message::TicketUpdated
          private

          def template_builder
            TemplateParamsBuilder
          end
        end
      end
    end
  end
end
