# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming -- included spec helper; not loaded as a Zeitwerk constant path
module MessageReceivedPayloadHelper
  def gchat_base_params(scope: 'GROUP')
    {
      query_text: 'test query',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      channel_context: {
        user_email: 'agent@example.com',
        account_id: 1,
        group_id: '1000001738',
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_id: 7839866231326600499,
        channel_thread_id: nil,
        channel_message_id: 'msg-123',
        markdown_text: nil,
        scope: scope
      },
      responses: []
    }.with_indifferent_access
  end

  def solution_articles_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'solution_articles', intent_meta: {} }]
    ).with_indifferent_access
  end

  def service_items_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'service_items', intent_meta: {} }]
    ).with_indifferent_access
  end

  def unknown_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'unknown', intent_meta: {} }]
    ).with_indifferent_access
  end

  def hybrid_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'hybrid', intent_meta: {} }]
    ).with_indifferent_access
  end

  def smalltalk_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'smalltalk', message_text: 'Hello!', intent_meta: {} }]
    ).with_indifferent_access
  end

  def static_actions_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'static_actions', intent_meta: {} }]
    ).with_indifferent_access
  end

  def gibberish_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'gibberish', intent_meta: {} }]
    ).with_indifferent_access
  end

  def loading_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'loading', intent_meta: {} }]
    ).with_indifferent_access
  end

  def create_service_request_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [
        {
          intent_type: 'create_service_request',
          intent_meta: { service_item_id: 1, fields: [], status: :VALID }
        }
      ]
    ).with_indifferent_access
  end

  def create_service_request_edited_intent_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [
        {
          intent_type: 'create_service_request_edited',
          intent_meta: { service_item_id: 1, fields: [], status: :VALID }
        }
      ]
    ).with_indifferent_access
  end

  def service_request_multiturn_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'service_request_multiturn', intent_meta: {} }]
    ).with_indifferent_access
  end

  def review_service_request_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'review_service_request', intent_meta: {} }]
    ).with_indifferent_access
  end

  def create_service_request_partial_form_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'create_service_request_partial_form', intent_meta: {} }]
    ).with_indifferent_access
  end

  def create_service_request_complex_form_params(scope: 'GROUP')
    gchat_base_params(scope: scope).merge(
      responses: [{ intent_type: 'create_service_request_complex_form', intent_meta: {} }]
    ).with_indifferent_access
  end
end
# rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming
