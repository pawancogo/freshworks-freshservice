# frozen_string_literal: true

module ServiceBot
  module Portal
    module Builders
      class RejectAction < BaseActions
        private

        def id
          "FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT"
        end

        def text
          I18n.t('integrations.portal_template.approval_reject')
        end

        def type
          "button"
        end

        def data
          {
            "conversation_id" => @params[:conversation_id],
            "parent_identifier" => @item.is_a?(Hash) ? @item[:id] : nil,
            "id" => @item.is_a?(Hash) ? @item[:id] : nil,
            "title" => @item.is_a?(Hash) ? @item[:title] : nil,
          }
        end
      end
    end
  end
end
