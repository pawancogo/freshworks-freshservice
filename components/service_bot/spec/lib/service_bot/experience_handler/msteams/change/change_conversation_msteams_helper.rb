# frozen_string_literal: true
module ChangeConversationMsteamsHelper
  def open_conversation_form_params(options = {})
    {
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "personal",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2022-09-15T13:53:53.587Z",
          "localTimestamp": "2022-09-15T13:53:53.587Z",
          "id": "f:f4919429-8ef4-0206-f9f6-003a623e0d56",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm--1_1UlHUyq4t1uotz_rQ",
            "name": "Shireesha Kallamadi",
            "aadObjectId": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "4cb163b7-14fb-4f5b-87ae-24f591fc895d",
            "id": "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "tenant": {
              "id": "4cb163b7-14fb-4f5b-87ae-24f591fc895d"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "1:1vbotxVeEixU1XsCsBUiNADD2NGC3Y3imBGNZAY1U4no"
            }
          },
          "replyToId": "1663249505178",
          "value": {
            "data": {
              "action_id": "FS_SERVICE_BOT_OPEN_CONVERSATION_FORM_IN_DM",
              "ticket_id": options[:ticket_id],
              "note_text": options[:note_text],
              "is_private_note": options[:is_private_note],
              "type": "task/fetch"
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2022-09-15T13:53:53.587Z",
          "rawLocalTimestamp": "2022-09-15T19:23:53.587+05:30",
          "callerId": "urn:botframework:azure"
        }
      }
    }.with_indifferent_access
  end

  def conversation_view_teams(ticket)
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": nil,
            "height": "medium",
            "width": "medium",
            "card": {
              "contentType": "application/vnd.microsoft.card.adaptive",
              "content": {
                "type": "AdaptiveCard",
                "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
                "version": "1.2",
                "body": [
                  {
                    "type": "Container",
                    "items": [
                      {
                        "type": "TextBlock",
                        "text": "Recent conversations",
                        "weight": "Bolder",
                        "spacing": "None",
                        "size": "ExtraLarge"
                      }
                    ],
                    "minHeight": "50px"
                  },
                  {
                    "type": "Container",
                    "items": [
                      {
                        "type": "Container",
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "📝  This section will display up to 5 recent conversations",
                            "wrap": true,
                            "weight": "Lighter",
                            "spacing": "Medium",
                            "size": "Medium"
                          }
                        ],
                        "minHeight": "30px"
                      },
                      {
                        "type": "Container",
                        "items": [
                          {
                            "type": "Container",
                            "items": [
                              {
                                "type": "ColumnSet",
                                "columns": [
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": ticket.notes[-1].user.name,
                                        "wrap": true,
                                        "weight": "Bolder",
                                        "size": "Medium",
                                        "horizontalAlignment": "Center"
                                      }
                                    ]
                                  },
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": format_date( ticket.notes[0].created_at),
                                        "wrap": true,
                                        "isSubtle": true,
                                        "size": "Small",
                                        "horizontalAlignment": "Center"
                                      }
                                    ]
                                  },
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": "(Private note)",
                                        "wrap": true,
                                        "weight": "Bolder",
                                        "size": "Small"
                                      }
                                    ]
                                  }
                                ],
                                "minHeight": "30px"
                              },
                              {
                                "type": "Container",
                                "items": [
                                  {
                                    "type": "TextBlock",
                                    "text": "Not given.",
                                    "wrap": true,
                                    "size": "Medium"
                                  }
                                ]
                              }
                            ],
                            "separator": true,
                            "spacing": "Padding",
                            "minHeight": "1px",
                            "horizontalAlignment": "Left",
                            "verticalContentAlignment": "Center"
                          },
                          {
                            "type": "Container",
                            "items": [
                              {
                                "type": "ColumnSet",
                                "columns": [
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": ticket.notes[-1].user.name,
                                        "wrap": true,
                                        "weight": "Bolder",
                                        "size": "Medium",
                                        "horizontalAlignment": "Center"
                                      }
                                    ]
                                  },
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": format_date( ticket.notes[0].created_at),
                                        "wrap": true,
                                        "isSubtle": true,
                                        "size": "Small",
                                        "horizontalAlignment": "Center"
                                      }
                                    ]
                                  },
                                  {
                                    "type": "Column",
                                    "width": "auto",
                                    "items": [
                                      {
                                        "type": "TextBlock",
                                        "text": "(Private note)",
                                        "wrap": true,
                                        "weight": "Bolder",
                                        "size": "Small"
                                      }
                                    ]
                                  }
                                ],
                                "minHeight": "30px"
                              },
                              {
                                "type": "Container",
                                "items": [
                                  {
                                    "type": "TextBlock",
                                    "text": "Not given.",
                                    "wrap": true,
                                    "size": "Medium"
                                  }
                                ]
                              }
                            ],
                            "separator": true,
                            "spacing": "Padding",
                            "minHeight": "1px",
                            "horizontalAlignment": "Left",
                            "verticalContentAlignment": "Center"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "Container",
                    "items": [
                      {
                        "type": "Input.Text",
                        "id": "note_text",
                        "placeholder": "Add your reply here",
                        "spacing": "ExtraLarge",
                        "isMultiline": true
                      },
                      {
                        "type": "Container",
                        "items": [
                          {
                            "type": "Input.ChoiceSet",
                            "isMultiSelect": true,
                            "id": "is_private_note",
                            "choices": [
                              {
                                "title": "Add as Private Note",
                                "value": "true"
                              }
                            ],
                            "style": "expanded",
                            "separator": true
                          },
                          {
                            "type": "TextBlock",
                            "text": "",
                            "wrap": true,
                            "color": "Attention",
                            "size": "Medium"
                          },
                          {
                            "type": "ActionSet",
                            "actions": [
                              {
                                "type": "Action.Submit",
                                "title": "Submit",
                                "data": {
                                  "msteams": {
                                    "type": "task/fetch"
                                  },
                                  "ticket_id": ticket.display_id,
                                  "action_id": "FS_SERVICE_BOT_MSTEAMS_CHANGE_ADD_REPLY_OR_NOTE_IN_DM",
                                  "default_locale": nil
                                }
                              },
                              {
                                "type": "Action.Submit",
                                "title": "Cancel",
                                "data": {
                                  "msteams": {
                                    "type": "task/fetch"
                                  },
                                  "action_id": "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP"
                                }
                              }
                            ]
                          }
                        ]
                      }
                    ],
                    "separator": true,
                    "spacing": "ExtraLarge"
                  }
                ]
              }
            }
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end

  def no_access_to_reply
    {type: "task", view: {task: {value: {title: nil, height: nil, width: nil, card: {contentType: "application/vnd.microsoft.card.adaptive", content: {"type" => "AdaptiveCard", "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "⚠️ Sorry, you do not have access to perform this action.", "weight" => "Bolder", "wrap" => true}]}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "auto", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Close", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP"}}], "horizontalAlignment" => "Left"}]}]}]}], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => {"width" => "Full"}}}}, type: "continue"}, responseType: "task"}}
  end

  def no_ticket_view
    {type: "task", view: {task: {value: {title: nil, height: nil, width: nil, card: {contentType: "application/vnd.microsoft.card.adaptive", content: {"type" => "AdaptiveCard", "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "Sorry! I couldn't find the ticket you're looking for. Is there anything else I could do?", "weight" => "Bolder", "wrap" => true}]}, {"type" => "Container", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => "auto", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Close", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP"}}], "horizontalAlignment" => "Left"}]}]}]}], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => {"width" => "Full"}}}}, type: "continue"}, responseType: "task"}}
  end

  def format_date(date)
    (Date.current.year == date.year) ? date.strftime('%a, %b %-d %l:%M %p') : date.strftime('%a, %Y, %b %-d %l:%M %p')
  end

  def create_change_note(params = {})
    test_note = FactoryBot.build(:itil_note,
                                  notable_id: params[:change_id],
                                  created_at: params[:created_at],
                                  user_id: params[:user_id],
                                  account_id: @account.id,
                                  notable_type: 'Itil::Change',
                                  body: params[:body],
                                  body_html: params[:body])
    test_note.to_emails = params[:to_emails] if params[:to_emails]
    test_note.save
    test_note
  end
end
