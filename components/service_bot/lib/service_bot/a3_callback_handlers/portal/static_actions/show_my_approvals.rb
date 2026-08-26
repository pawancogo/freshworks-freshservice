# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        class ShowMyApprovals < Base
          include Concerns::ApprovalConcern

          private

          def approval_items
            super.map do |item|
              item[:actions] = build_actions_for_item(item)
              item
            end
          end

          def build_actions_for_item(item_data)
            action_params = { conversation_id: conversation_id }

            [
              ServiceBot::Portal::Builders::ApproveAction.new(params: action_params, item: item_data).build,
              ServiceBot::Portal::Builders::RejectAction.new(params: action_params, item: item_data).build
            ]
          end

          def action_buttons
            [{
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
              type: 'button',
              text: I18n.t('integrations.portal_template.all_approvals'),
              data: {}
            }]
          end
        end
      end
    end
  end
end
