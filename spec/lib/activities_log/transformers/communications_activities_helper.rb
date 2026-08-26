# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module CommunicationsActivitiesHelper
      def construct_communication_activity_response(actor, content, payload_type)
        {
          'links' => [],
          'data' => [
            {
              'actor' => actor,
              'timestamp' => 3.days.ago.to_f,
              'object' => { 'type' => 'ticket', 'id' => 1 },
              'account_id' => '1',
              'content' => content,
              'payload_type' => payload_type
            }
          ]
        }
      end

      def construct_email_communication_create(notifiers:, subject: 'Major incident in payment service.', communication_id: Faker::Number.number(digits: 8))
        content = {
          "event_info": {
            "ip_address": "127.0.0.1",
            "message_uuid": "65ff1813-40c9-45d7-8f21-46b0de078969"
          },
          "properties": {
            "id": communication_id,
            "object_id": 1234,
            "object_type": {
              "id": 1,
              "name": "ticket"
            },
            "sender_id": 1,
            "sender_email": "sender@freshworks.com",
            "subject": subject,
            "account_id": 1,
            "workspace_id": 2,
            "channel_communications": [
              {
                "channel_type": {
                  "id": 1,
                  "name": "email"
                },
                "notifiers": notifiers,
                "meta_info": nil,
                "remote_integratable_id": nil
              }
            ]
          },
          "changes": {
            "model_changes": {
              "id": [
                nil,
                119
              ],
              "object_id": [
                nil,
                123221
              ],
              "object_type": [
                nil,
                {
                  "id": 1,
                  "name": "ticket"
                }
              ],
              "sender_id": [
                nil,
                1
              ],
              "sender_email": [
                nil,
                "sender@freshworks.com"
              ],
              "subject": [
                nil,
                "Major incident in payment service."
              ],
              "account_id": [
                nil,
                88888884
              ],
              "workspace_id": [
                nil,
                1
              ],
              "channel_communications": [
                nil,
                {
                  "channel_type": {
                    "id": 1,
                    "name": "email"
                  },
                  "notifiers": [
                    {
                      "id": 24,
                      "type": "agent",
                      "address": "vimalkumar.selvapathy@freshworks.com",
                    },
                    {
                      "id": 25,
                      "type": "requester",
                      "address": "andrea@freshservice.com",
                    }
                  ],
                  "meta_info": nil,
                  "remote_integratable_id": nil
                }
              ]
            }
          },
          "associations": {
            "ticket": {
              "id": 109,
              "display_id": 109,
              "human_display_id": "#INC-109"
            }
          }
        }
        construct_communication_activity_response(agent_actor, content, 'communication_create')
      end

      def construct_zoom_create
        content = {
          "associations": {
            "ticket": {
              "display_id": 61,
              "human_display_id": "MI-61",
              "id": 131366
            }
          },
          "changes": {
            "model_changes": {
              "meta_info": [
                nil,
                {
                  "join_url": "https://us05web.zoom.us/j/83072067393?pwd=BERiu3p675lVG9Mj2hybUgUanAyBW0.1",
                  "meeting_id": 83072067393
                }
              ],
              "updated_at": [
                "2023-09-13T12:17:23+05:30",
                "2023-09-13T12:18:00+05:30"
              ]
            },
            "system_changes": [],
            "misc_changes": {}
          },
          "event_info": {
            "ip_address": "34.200.131.8",
            "message_uuid": "f4aca187-a54b-4552-9096-69dcaedb9e5a"
          },
          "properties": {
            "channel_communications": [
              {
                "channel_type": {
                  "id": 2,
                  "name": "zoom"
                },
                "meta_info": {
                  "join_url": "https://us05web.zoom.us/j/83072067393?pwd=BERiu3p675lVG9Mj2hybUgUanAyBW0.1",
                  "meeting_id": 83072067393
                },
                "notifiers": nil,
                "remote_integratable_id": "83072067393"
              }
            ],
            "id": 770000195,
            "object_id": 61,
            "object_type": {
              "id": 1,
              "name": "tickets"
            },
            "sender_email": "fsitomdemo@gmail.com",
            "sender_id": 36695,
            "subject": nil,
            "workspace_id": 2
          }
        }
        construct_communication_activity_response(agent_actor, content, 'communication_create')
      end

      def construct_zoom_update(status)
        content = {
          "associations": {
            "ticket": {
              "display_id": 61,
              "human_display_id": "MI-61",
              "id": 131366
            }
          },
          "changes": {
            "model_changes": {
              "meta_info": [
                {
                  "join_url": "https://us05web.zoom.us/j/83072067393?pwd=BERiu3p675lVG9Mj2hybUgUanAyBW0.1",
                  "meeting_id": 83072067393
                },
                {
                  "join_url": "https://us05web.zoom.us/j/83072067393?pwd=BERiu3p675lVG9Mj2hybUgUanAyBW0.1",
                  "meeting_id": 83072067393,
                  "status": status
                }
              ],
              "updated_at": [
                "2023-09-13T12:17:23+05:30",
                "2023-09-13T12:18:00+05:30"
              ]
            },
            "system_changes": [],
            "misc_changes": {}
          },
          "event_info": {
            "ip_address": "34.200.131.8",
            "message_uuid": "f4aca187-a54b-4552-9096-69dcaedb9e5a"
          },
          "properties": {
            "channel_communications": [
              {
                "channel_type": {
                  "id": 2,
                  "name": "zoom"
                },
                "meta_info": {
                  "join_url": "https://us05web.zoom.us/j/83072067393?pwd=BERiu3p675lVG9Mj2hybUgUanAyBW0.1",
                  "meeting_id": 83072067393,
                  "status": status
                },
                "notifiers": nil,
                "remote_integratable_id": "83072067393"
              }
            ],
            "id": 770000195,
            "object_id": 61,
            "object_type": {
              "id": 1,
              "name": "tickets"
            },
            "sender_email": "fsitomdemo@gmail.com",
            "sender_id": 36695,
            "subject": nil,
            "workspace_id": 2
          }
        }
        construct_communication_activity_response(agent_actor, content, 'communication_update')
      end
    end
  end
end
