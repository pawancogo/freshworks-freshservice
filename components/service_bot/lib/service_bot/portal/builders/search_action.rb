# frozen_string_literal: true
module ServiceBot
  module Portal
    module Builders
      class SearchAction < BaseActions
        private

        def id
          "FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH"
        end

        def text
          I18n.t('integrations.portal_template.search')
        end

        def type
          "button"
        end

        def data
          {
            "conversation_id": @params[:conversation_id],
          }
        end
      end
    end
  end
end
