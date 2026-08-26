# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class ApprovalsListHandler < BaseIntentHandler
        private

        def content_type
          'approvals'
        end

        def items
          raw_items = Array.wrap(items_payload)

          raw_items.map do |item|
            item_with_actions = item.dup
            item_with_actions[:actions] = build_actions_for_item(item_with_actions)
            item_with_actions
          end
        end

        def items_payload
          ::Itil::ApprovalBlueprint.render_as_hash(@template_params[:approvals], view: :va_portal_approval_card)
        end

        def build_actions_for_item(item_data)
          actions = []

          actions << ServiceBot::Portal::Builders::ApproveAction.new(
              params: @params,
              item: item_data
            ).build

          actions << ServiceBot::Portal::Builders::RejectAction.new(
              params: @params,
              item: item_data
            ).build
          actions
        end

        def action_array
          [build_base_action]
        end

        def build_base_action
          base_action = {
            id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
            type: 'button',
            text: I18n.t('integrations.portal_template.all_approvals'),
            data: {}
          }

          base_action
        end
      end
    end
  end
end
