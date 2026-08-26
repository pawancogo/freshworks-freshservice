# frozen_string_literal: true
# {
#   "channelId": null,
#   "channelType": "MS_TEAMS",
#   "to": "andrea@freshservice.com",
#   "message": {
#     "content": {
#       "type": "INTERACTIVE"
#     }
#   },
#   "override": {
#     "MS_TEAMS": {
#       "version": "2.0",
#       "type": "ADAPTIVE CARD",
#       "template": {
#         "type": "AdaptiveCard",
#         "version": "1.2",
#         "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
#         "fallbackText": "Adaptive card version not supported",
#         "body": [{
#           "type": "Container",
#           "separator": true,
#           "items": [{
#             "type": "TextBlock",
#             "text": "${message}",
#             "wrap": true,
#             "horizontalAlignment": "Left",
#             "separator": true,
#             "spacing": "None",
#             "color": "Dark"
#           }],
#           "style": "emphasis",
#           "bleed": true
#         }, {
#           "type": "Container",
#           "items": [{
#             "$data": "${ticket}",
#             "separator": true,
#             "type": "Container",
#             "spacing": "Padding",
#             "horizontalAlignment": "Left",
#             "items": [{
#               "type": "ColumnSet",
#               "columns": [{
#                 "type": "Column",
#                 "items": [{
#                   "type": "TextBlock",
#                   "text": "[[#${human_display_id}]](${$root.account_domain}/support/tickets/${display_id})",
#                   "weight": "Bolder",
#                   "wrap": true,
#                   "size": "Large",
#                   "color": "Warning"
#                 }, {
#                   "type": "TextBlock",
#                   "text": "${subject}",
#                   "size": "Medium",
#                   "wrap": true,
#                   "weight": "Bolder",
#                   "maxLines": 2
#                 }],
#                 "width": 75,
#                 "horizontalAlignment": "Left",
#                 "verticalContentAlignment": "Center"
#               }]
#             }]
#           }]
#         }, {
#           "type": "Container",
#           "items": [{
#             "type": "ActionSet",
#             "actions": [{
#               "type": "Action.ShowCard",
#               "title": "${$root.translations.reply}",
#               "id": "reply_button_${ticket.display_id}",
#               "card": {
#                 "type": "AdaptiveCard",
#                 "body": [{
#                   "type": "Container",
#                   "items": [{
#                     "type": "Input.Text",
#                     "id": "reply_text_${ticket.display_id}",
#                     "placeholder": "${$root.translations.add_a_comment}",
#                     "isMultiline": true
#                   }]
#                 }],
#                 "actions": [{
#                   "type": "Action.Submit",
#                   "title": "${$root.translations.submit}",
#                   "data": {
#                     "ticket_id": "${ticket.display_id}",
#                     "action": "ticket_reply"
#                   }
#                 }],
#                 "$schema": "http://adaptivecards.io/schemas/adaptive-card.json"
#               }
#             }, {
#               "type": "Action.OpenUrl",
#               "title": "${$root.translations.more_details}",
#               "url": "${$root.account_domain}/support/tickets/${ticket.display_id}"
#             }]
#           }]
#         }]
#       },
#       "values": {
#         "query_info": null,
#         "message": "Your ticket has been marked as **Closed** ",
#         "account_domain": "https://localhost.freshservice-dev.com",
#         "translations": {
#           "reply": "Reply",
#           "add_a_comment": "Add a reply (mandatory)",
#           "submit": "Submit",
#           "more_details": "View Details"
#         },
#         "ticket": {
#           "display_id": 323,
#           "human_display_id": "INC-323",
#           "subject": "What’s wrong with my email?"
#         }
#       },
#       "replyToId": null
#     }
#   }
# }
class ServiceBot::Message::PayloadFactory
  def initialize(template: nil, values:, type: :card, to: User.current.email, reply_to_id: nil, params: nil)
    @template = template
    @values = values
    @to = to
    @reply_to_id = reply_to_id
    @type = type
    @params = params
    @tenant_id = @params&.dig(:channel_context, :channel_unique_id) || @params&.dig(:client, :channel_unique_id)
  end

  def call
    if Account.current.mee_msteams_streaming? && @type.eql?(:typing)
      stream_payload
    else
      @type.eql?(:text) ? text_payload : card_payload
    end
  end

  def card_payload
    {
      "channelId": channel_id,
      "channelType": 'MS_TEAMS',
      "to": @to,
      "message": {
        "content": {
          "type": 'INTERACTIVE'
        }
      },
      "override": {
        "MS_TEAMS": {
          "version": '2.0',
          "type": 'ADAPTIVE CARD',
          "template": ServiceBot::Template.new(template: @template).call,
          "values": default_values.merge(@values),
          "replyToId": @reply_to_id
        }
      }
    }
  end

  def text_payload
    {
      "channelId": channel_id,
      "channelType": 'MS_TEAMS',
      "to": @to,
      "message": {
        "content": {
          "type": 'TEXT',
          "text": @values
        }
      }
    }
  end

  def stream_payload
    payload = {
      "is_markdown": true,
      "reference_id": @values[:reference_id],
      "body": {
        "MS_TEAMS": {
          "type": "TYPING",
          "text": @values[:text],
          "entity_type": "STREAM_ENTITY",
          "entities": [stream_info]
        }
      },
      "realm": "ms_teams",
      "act_as": "bot"
    }
    if Account.current.mee_msteams_copilot_dm? && group_chat_conversation?
      payload[:realm_group_chat_id] = @params.dig(:channel_context, :ext_conversation_id)
    else
      payload[:user_email] = @to
    end
    payload
  end

  def group_chat_conversation?
    return false if @params.nil?

    @params.dig(:channel_context, :ext_conversation_type) == 'groupChat' && @params.dig(:channel_context, :ext_conversation_id).present?
  end

  private

  def default_values
    { account_domain: "https://#{current_portal.host}" }
  end

  def current_portal
    Portal.current || Account.current.main_portal
  end

  def channel_id
    VirtualAgent::App.new(name: :msteams, tenant_id: @tenant_id).channel_id
  end

  def stream_info
    {
      "type" => "streaminfo",
      "streamType" => "informative",
      "streamSequence" => @values[:stream_sequence]
    }.tap do |info|
      info["streamId"] = @values[:stream_id] unless @values[:stream_sequence].to_i == 1
    end
  end
end
