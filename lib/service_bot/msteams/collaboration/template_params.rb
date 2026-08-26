# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Collaboration
      class TemplateParams
        def initialize(context_item)
          @context_item = context_item
        end

        def template_params
          {
            initiator: User.current.first_name(strip: true),
            ticket: @context_item
          }
        end
      end
    end
  end
end
