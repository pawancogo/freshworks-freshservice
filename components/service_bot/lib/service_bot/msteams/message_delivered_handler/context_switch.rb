# frozen_string_literal: true

module ServiceBot
  module Msteams
    module MessageDeliveredHandler
      class ContextSwitch
        include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
        def initialize(params:)
          @params = params
        end

        def call
          return unless context_switch_key_exists? && chat_ai_agent_deployed_in_account_level?
          set_current_user
          set_locale
          post_context_switch_to_agent_studio
        end

        private

        def reference_id
          @params.dig(:item, :reference_id)
        end

        def context_switch_key_exists?
          BaseRedis.key_exists?(reference_id)
        end

        def context_switch_data
          @context_switch_data ||= JSON.parse(BaseRedis.get_key(reference_id))
        end

        def conversation_id
          reference_id.split(':')[2]
        end

        def set_current_user
          Account.current.users.find_by(id: context_switch_data['user_id']).make_current
        end

        def set_locale
          Helpdesk::Utils::LocaleMethods.set_locale
        end

        def post_context_switch_to_agent_studio
          IntegrationServices::Services::A3::ContextSwitch.new(payload: agent_studio_context_switch_payload).call
        end

        def agent_studio_context_switch_payload
          {
            parent_tenant_ticket_id: conversation_id,
            context_switch_tenant_ticket_id: "#{Account.current.id}_#{context_switch_data['user_id']}",
            channel_product: 'MS_TEAMS',
            user_id: context_switch_data['user_id']
          }
        end
      end
    end
  end
end
