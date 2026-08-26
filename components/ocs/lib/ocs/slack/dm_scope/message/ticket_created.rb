# frozen_string_literal: true

module Ocs
  module Slack
    module DmScope
      module Message
        class TicketCreated < Channel::DmScope::Message::TicketCreated
          private
          def template_builder
            TemplateParamsBuilder
          end
        end
      end
    end
  end
end
