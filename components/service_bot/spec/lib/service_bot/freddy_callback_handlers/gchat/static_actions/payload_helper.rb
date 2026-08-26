# frozen_string_literal: true

module Components
  module ServiceBot
    module Spec
      module Lib
        module ServiceBot
          module FreddyCallbackHandlers
            module Gchat
              module StaticActions
                module PayloadHelper
                  def static_action_params(options = {})
                    scope = options[:scope] || 'GROUP'
                    group_channel = scope == 'GROUP'
                    group_thread_id = group_channel ? '1671093826.779729' : nil

                    {
                      product: 'freshservice',
                      advice_callback_url: 'https://localhost.freshservice.com/answer_bot/freddy/gchat/intent',
                      account_id: '1',
                      group_id: '27000006048',
                      query_text: options[:query_text] || 'show my tickets',
                      query_text_locale: 'en',
                      conversation_id: '3fcb380d-d222-4d26-9a95-a3265b71718b',
                      message_id: '4e1cc968-6b69-48a1-9673-59731eb10366',
                      channel_type: 'chat',
                      channel_product: 'gchat',
                      channel_context: {
                        user_email: 'sample@freshservice.com',
                        channel_unique_id: 'gchat-workspace-123',
                        realm_workspace_id: 'gchat-workspace-123',
                        channel_type: 'gchat',
                        account_id: '1',
                        request_id: '214aac02-b525-4cb0-98ff-9bde7107cf11',
                        portal_id: '27000006048',
                        fs_request_id: '86430c62-34dd-997b-bbea-8e048073f9d5',
                        user_id: 100,
                        event_type: options[:event_type] || 'app_mention',
                        scope: scope,
                        group_id: group_channel ? '33000005005' : nil,
                        channel_thread_id: group_thread_id,
                        channel_message_id: group_thread_id
                      },
                      responses: [
                        {
                          message_id: '4e1cc968-6b69-48a1-9673-59731eb10366',
                          conversation_id: '3fcb380d-d222-4d26-9a95-a3265b71718b',
                          intent_type: 'static_actions',
                          intent_meta: {
                            action_class: 'fservice_requester_actions',
                            action: options[:action] || 'show_my_tickets'
                          },
                          keyword_query: 'show tickets',
                          nlu_intent: 'static_actions'
                        }
                      ],
                      id: 'gchat'
                    }.with_indifferent_access
                  end
                end
              end
            end
          end
        end
      end
    end
  end
end

# Alias for backward compatibility so specs can keep using include GchatStaticActionsPayloadHelper
GchatStaticActionsPayloadHelper = Components::ServiceBot::Spec::Lib::ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::PayloadHelper
