# frozen_string_literal: true

module PortalIntentParamsHelper
  def base_params(intent_type:, intent_meta: {}, message_text: nil)
    {
      responses: [
        {
          message_id: '12345-67890-abcdef',
          trace_id: 'trace-12345-67890',
          conversation_id: 'conv-12345-67890',
          intent_type: intent_type,
          intent_meta: intent_meta,
          message_text: message_text,
          search_keywords: 'test keywords'
        }
      ],
      conversation_id: 'conv-12345-67890',
      message_id: '12345-67890-abcdef',
      channel_context: {
        event_type: 'message_received',
        scope: 'DM',
        channel_type: 'support_portal',
        rts_channel: 'rts-channel-123',
        request_id: 'req-123'
      }
    }
  end

  def smalltalk_params
    base_params(
      intent_type: 'smalltalk',
      message_text: 'Hello there!'
    )
  end

  def solution_articles_params(summarized_content: 'Article summary', articles: [], status: 'SUMMARIZED')
    base_params(
      intent_type: 'solution_articles',
      intent_meta: {
        summarized_content: summarized_content,
        status: status,
        articles: articles
      }
    )
  end

  def solution_articles_multiturn_params(summarized_content: 'This is a summarized response.')
    base_params(
      intent_type: 'solution_articles_multiturn',
      intent_meta: {
        summarized_content: summarized_content
      }
    )
  end

  def unknown_params(status: nil, message: nil)
    base_params(
      intent_type: 'unknown',
      intent_meta: {
        status: status
      },
      message_text: message
    )
  end

  def policy_violation_params
    unknown_params(status: 'RESPONSIBLE_AI_POLICY_VIOLATION')
  end

  def followup_params
    unknown_params(
      status: 'FOLLOWUP_FOR_INTENT_DETECTION',
      message: 'Please provide more details.'
    )
  end

  def attachment_not_supported_params
    unknown_params(status: 'ATTACHMENT_NOT_SUPPORTED')
  end

  def params_with_message(message_text)
    base_params(intent_type: 'unknown').merge(message: message_text)
  end

  def static_actions_params(action:)
    base_params(
      intent_type: 'static_actions',
      intent_meta: {
        action: action
      }
    )
  end

  def show_specific_ticket_params
    static_actions_params(action: 'show_specific_ticket')
  end

  def show_my_tickets_params
    static_actions_params(action: 'show_my_tickets')
  end

  def show_my_closed_tickets_params
    static_actions_params(action: 'show_my_closed_tickets')
  end

  def show_my_pending_tickets_params
    static_actions_params(action: 'show_my_pending_tickets')
  end

  def report_incident_params
    static_actions_params(action: 'report_incident')
  end

  def show_my_approvals_params
    static_actions_params(action: 'show_my_approvals')
  end

  def static_action_params
    static_actions_params(action: 'show_my_tickets')
  end
end
