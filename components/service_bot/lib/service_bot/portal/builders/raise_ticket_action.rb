# frozen_string_literal: true

module ServiceBot
  module Portal
    module Builders
      class RaiseTicketAction < ServiceBot::Portal::Builders::BaseActions
        def initialize(params:, action_type: nil)
          super(params: params)
          @action_type = action_type
        end

        def id
          "FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET"
        end

        def type
          @action_type || "button"
        end

        def text
          I18n.t('integrations.portal_template.create_ticket')
        end

        def data
          {
            conversation_id: first_response[:conversation_id]
          }
        end
      end
    end
  end
end
