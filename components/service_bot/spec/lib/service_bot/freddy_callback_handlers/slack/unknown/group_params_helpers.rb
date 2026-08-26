# frozen_string_literal: true
module GroupParamsHelper
  def group_params(intent_type: 'unknown', nlu_intent: 'keyword', solution_articles_enabled: true, service_items_enabled: true, event_type: 'app_mention', status: nil)
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent',
      account_id: '610000854',
      group_id: '797',
      query_text: ' group scope',
      query_text_locale: 'en',
      intent_preferences: {
        smalltalk_enabled: false,
        nlu_enabled: true,
        solution_articles_enabled: true,
        solution_articles_include_private: true,
        solution_articles_size: 10,
        service_items_enabled: true,
        service_items_include_private: true,
        service_items_size: 10,
        static_actions_enabled: false,
        static_action_classes: %w[
          fservice_agent_actions
          fservice_requester_actions
        ],
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: 'ce6341dc-8f72-44e8-990d-5c86c16db69b',
      message_id: '5b7f7c97-546a-4015-be87-bf35c5f7a020',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        channel_unique_id: 'ABCD1234',
        user_email: User.current.email,
        channel_id: 7839866231326568533,
        channel_type: 'SLACK',
        account_id: 610000854,
        request_id: 'd52e1389-edc6-4ae8-a0c9-d3299270c943',
        portal_id: 797,
        recieved_at: 1633336727430,
        fs_request_id: 'df72f5a7-7833-4560-851a-f0db0885ca54',
        user_id: 9968,
        event_type: 'app_mention',
        channel_message_id: '1633336726.000800',
        channel_thread_id: nil,
        group_id: 7839866231326592759,
        event_type: event_type,
        scope: 'GROUP',
        intent_preferences: {
          solution_articles_enabled: solution_articles_enabled,
          service_items_enabled: service_items_enabled
        }
      },
      responses: [
        {
          message_id: '08edf6de-0a22-4dc6-9c5c-c339ede4e5cb',
          trace_id: '5b7f7c97-546a-4015-be87-bf35c5f7a020',
          intent_type: intent_type,
          intent_meta: {
            status: status
          },
          nlu_intent: nlu_intent
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  def api_response
    Faraday::Response.new(status: 200, body: {})
  end

  def stub_api_response
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(api_response)
  end

  def conversation_support_response_not_found
    { 'is_markdown' => false, 'body' => { 'SLACK' => { 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message'), 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message')} }] } }, 'realm' => 'slack', 'realm_thread_id' => '1633336726.000800', 'realm_workspace_id' => 'ABCD1234', 'reference_id' => nil, 'group_id' => 7839866231326592759 }
  end

  def feedback_with_button
    { is_markdown: false, visible_to: 'sample@freshservice.com', body: { 'SLACK' => { 'blocks' => [{ 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsup:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES","group_id":7839866231326592759,"parent_thread_id":null,"trace_id":"5b7f7c97-546a-4015-be87-bf35c5f7a020","query_text":" group scope","conversation_id":"ce6341dc-8f72-44e8-990d-5c86c16db69b","ext_channel_id":null,"channel_unique_id":"ABCD1234","data":null,"context":null}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsdown:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO","group_id":7839866231326592759,"parent_thread_id":null,"trace_id":"5b7f7c97-546a-4015-be87-bf35c5f7a020","query_text":" group scope","conversation_id":"ce6341dc-8f72-44e8-990d-5c86c16db69b","ext_channel_id":null,"channel_unique_id":"ABCD1234","data":null,"context":null}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':admission_tickets:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_GROUP","group_id":7839866231326592759,"parent_thread_id":null,"trace_id":"5b7f7c97-546a-4015-be87-bf35c5f7a020","query_text":" group scope","is_helpful":false,"ask_feedback":null,"conversation_id":"ce6341dc-8f72-44e8-990d-5c86c16db69b","ext_channel_id":null,"channel_unique_id":"ABCD1234"}', 'action_id' => 'FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_GROUP' }]}]}}, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759}
  end
end
