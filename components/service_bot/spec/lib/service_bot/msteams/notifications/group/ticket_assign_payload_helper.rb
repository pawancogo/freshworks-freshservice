# frozen_string_literal: true
module TicketAssignPayloadHelper
  def incident_template(ticket)
    {
      "is_markdown": true,
      "body": {
        "MS_TEAMS": {
          "type": "ADAPTIVE_CARD",
          "card_info": {
            "type": "AdaptiveCard",
            "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
            "version": "1.2",
            "msteams": {
              "width": "Full"
            },
            "body": [
              {
                "type": "Container",
                "separator": true,
                "items": [
                  {
                    "type": "TextBlock",
                    "text": "**#{User.current.name}** assigned ticket to this group",
                    "wrap": true,
                    "horizontalAlignment": "left",
                    "separator": true,
                    "spacing": "none"
                  }
                ],
                "style": "emphasis",
                "bleed": true
              },
              {
                "type": "Container",
                "items": [
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "[[##{ticket.human_display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})",
                            "weight": "Bolder",
                            "size": "Large",
                            "wrap": true
                          },
                          {
                            "type": "TextBlock",
                            "text": "#{ticket.subject}",
                            "weight": "Bolder",
                            "size": "Large",
                            "wrap": true,
                            "maxLines": 2
                          }
                        ],
                        "width": 75,
                        "horizontalAlignment": "Left",
                        "verticalContentAlignment": "Center"
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": "stretch",
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": ticket.description.truncate(500),
                            "wrap": true
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Status"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Open",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Priority"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Low",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Due by"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "{{DATE(#{ticket.due_by.iso8601}, SHORT)}} at {{TIME(#{ticket.due_by.iso8601})}}",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  }
                ]
              },
              {
                "type": "Container",
                "spacing": "ExtraLarge",
                "items": [
                  {
                    "type": "ActionSet",
                    "actions": [
                      {
                        "type": "Action.Submit",
                        "title": "Update",
                        "data": {
                          "msteams": {
                            "type": "task/fetch"
                          },
                          "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP",
                          "ticket_id": ticket.display_id,
                          "set_default_locale": true
                        }
                      },
                      {
                        "type": "Action.Submit",
                        "title": "Reply to ticket",
                        "data": {
                          "msteams": {
                            "type": "task/fetch"
                          },
                          "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP",
                          "ticket_id": ticket.display_id,
                          "set_default_locale": true
                        }
                      }
                    ]
                  }
                ]
              }
            ]
          }
        }
      },
      "realm": "ms_teams",
      "realm_thread_id": nil,
      "group_id": 1,
      "act_as": "bot"
    }
  end

  def service_request_template(ticket, item)
    {
      "is_markdown": true,
      "body": {
        "MS_TEAMS": {
          "type": "ADAPTIVE_CARD",
          "card_info": {
            "type": "AdaptiveCard",
            "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
            "version": "1.2",
            "msteams": {
              "width": "Full"
            },
            "body": [
              {
                "type": "Container",
                "separator": true,
                "items": [
                  {
                    "type": "TextBlock",
                    "text": "**#{User.current.name}** assigned ticket to this group",
                    "wrap": true,
                    "horizontalAlignment": "left",
                    "separator": true,
                    "spacing": "none"
                  }
                ],
                "style": "emphasis",
                "bleed": true
              },
              {
                "type": "Container",
                "items": [
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "[[##{ticket.human_display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})",
                            "weight": "Bolder",
                            "size": "Large",
                            "wrap": true
                          },
                          {
                            "type": "TextBlock",
                            "text": "#{ticket.subject}",
                            "weight": "Bolder",
                            "size": "Large",
                            "wrap": true,
                            "maxLines": 2
                          }
                        ],
                        "width": 75,
                        "horizontalAlignment": "Left",
                        "verticalContentAlignment": "Center"
                      },
                      {
                        "type": "Column",
                        "width": 25,
                        "horizontalAlignment": "Right",
                        "verticalContentAlignment": "Center",
                        "items": [
                          {
                            "type": "Image",
                            "url": "https://www.google.com"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": "stretch",
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "#{ticket.description.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)}",
                            "wrap": true
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Status"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Open",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Priority"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Low",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Due by"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "{{DATE(#{ticket.due_by.iso8601}, SHORT)}} at {{TIME(#{ticket.due_by.iso8601})}}",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "ColumnSet",
                    "columns": [
                      {
                        "type": "Column",
                        "width": 25,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "Total Cost"
                          }
                        ]
                      },
                      {
                        "type": "Column",
                        "width": 75,
                        "items": [
                          {
                            "type": "TextBlock",
                            "text": "$0.00",
                            "weight": "Bolder"
                          }
                        ]
                      }
                    ]
                  },
                  {
                    "type": "Container",
                    "items": [
                      {
                        "type": "ColumnSet",
                        "columns": [
                          {
                            "type": "Column",
                            "items": [
                              {
                                "type": "TextBlock",
                                "text": "Requested item(s)",
                                "weight": "Bolder"
                              }
                            ],
                            "width": 50
                          },
                          {
                            "type": "Column",
                            "spacing": "Large",
                            "items": [
                              {
                                "type": "TextBlock",
                                "text": "Quantity",
                                "wrap": true,
                                "horizontalAlignment": "Left",
                                "weight": "Bolder"
                              }
                            ],
                            "width": 15
                          },
                          {
                            "type": "Column",
                            "items": [
                              {
                                "type": "TextBlock",
                                "text": "Price",
                                "horizontalAlignment": "Left",
                                "weight": "Bolder"
                              }
                            ],
                            "width": 15
                          },
                          {
                            "type": "Column",
                            "id": "req_items_down",
                            "spacing": "Small",
                            "verticalContentAlignment": "Center",
                            "items": [
                              {
                                "type": "Image",
                                "selectAction": {
                                  "type": "Action.ToggleVisibility",
                                  "title": "collapse",
                                  "targetElements": %w[
                                    req_items_up
                                    req_items_down
                                    requested_items
                                  ]
                                },
                                "url": "https://adaptivecards.io/content/down.png",
                                "width": "20px",
                                "altText": "collapsed"
                              }
                            ],
                            "width": "auto"
                          },
                          {
                            "type": "Column",
                            "id": "req_items_up",
                            "isVisible": false,
                            "spacing": "Small",
                            "verticalContentAlignment": "Center",
                            "items": [
                              {
                                "type": "Image",
                                "selectAction": {
                                  "type": "Action.ToggleVisibility",
                                  "title": "expand",
                                  "targetElements": %w[
                                    req_items_down
                                    req_items_up
                                    requested_items
                                  ]
                                },
                                "url": "https://adaptivecards.io/content/up.png",
                                "width": "20px",
                                "altText": "expanded"
                              }
                            ],
                            "width": "auto"
                          }
                        ]
                      }
                    ],
                    "style": "emphasis",
                    "bleed": true
                  },
                  {
                    "type": "Container",
                    "id": "requested_items",
                    "items": [
                      {
                        "type": "Container",
                        "items": [
                          {
                            "type": "ColumnSet",
                            "columns": [
                              {
                                "type": "Column",
                                "items": [
                                  {
                                    "type": "TextBlock",
                                    "text": item.name,
                                    "wrap": true
                                  }
                                ],
                                "width": 50
                              },
                              {
                                "type": "Column",
                                "spacing": "Large",
                                "items": [
                                  {
                                    "type": "TextBlock",
                                    "text": "--",
                                    "horizontalAlignment": "Left"
                                  }
                                ],
                                "width": 15
                              },
                              {
                                "type": "Column",
                                "items": [
                                  {
                                    "type": "TextBlock",
                                    "text": "--",
                                    "wrap": true,
                                    "horizontalAlignment": "Left"
                                  }
                                ],
                                "width": 15
                              },
                              {
                                "type": "Column",
                                "items": [
                                  {
                                    "type": "TextBlock"
                                  }
                                ],
                                "width": "20px"
                              }
                            ]
                          }
                        ]
                      }
                    ],
                    "isVisible": false
                  }
                ]
              },
              {
                "type": "Container",
                "spacing": "ExtraLarge",
                "items": [
                  {
                    "type": "ActionSet",
                    "actions": [
                      {
                        "type": "Action.Submit",
                        "title": "Update",
                        "data": {
                          "msteams": {
                            "type": "task/fetch"
                          },
                          "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP",
                          "ticket_id": ticket.display_id,
                          "set_default_locale": true
                        }
                      },
                      {
                        "type": "Action.Submit",
                        "title": "Reply to ticket",
                        "data": {
                          "msteams": {
                            "type": "task/fetch"
                          },
                          "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP",
                          "ticket_id": ticket.display_id,
                          "set_default_locale": true
                        }
                      }
                    ]
                  }
                ]
              }
            ]
          }
        }
      },
      "realm": "ms_teams",
      "realm_thread_id": nil,
      "group_id": 1,
      "act_as": "bot"
    }
  end

  def payload(id, user_id)
    { params: { object_id: id, options: { doer_id: user_id } } }
  end
end
