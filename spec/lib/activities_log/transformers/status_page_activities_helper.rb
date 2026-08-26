# frozen_string_literal: true
module ActivitiesLog
  module Transformers
    module StatusPageActivitiesHelper
      def construct_sp_activity_response(actor, content, payload_type)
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

      def construct_sp_incident_create_without_services(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'display_id' => 123,
            'title' => 'status page incident title',
            'description' => 'status page incident description',
            'started_at' => '2023-06-21T08:35:26Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T08:35:26Z',
            'ended_at' => nil,
            'user_id' => 5678,
            'status' => 1
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {
            'id' => [nil, 1234],
            'display_id' => [nil, 123],
            'external_display_id' => [nil, 1234],
            'status_page_id' => [nil, 1],
            'account_id' => [nil, 1],
            'title' => [nil, 'status page incident title'],
            'description' => [nil, 'status page incident description'],
            'started_at' => [nil, '2023-06-21T08:35:26Z'],
            'user_id' => [nil, 5678],
            'status' => [nil, 1],
            'type' => [nil, 'Incident'],
            'created_at' => [nil, '2023-06-21T08:35:26Z'],
            'updated_at' => [nil, '2023-06-21T08:35:26Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_create')
      end

      def construct_sp_incident_create(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 1234,
            'display_id' => 123,
            'title' => 'status page incident title',
            'description' => 'status page incident description',
            'started_at' => '2023-06-21T08:35:26Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T08:35:26Z',
            'ended_at' => nil,
            'user_id' => 5678,
            'status' => 1
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {
            'id' => [nil, 1234],
            'display_id' => [nil, 123],
            'external_display_id' => [nil, 1234],
            'status_page_id' => [nil, 1],
            'account_id' => [nil, 1],
            'title' => [nil, 'status page incident title'],
            'description' => [nil, 'status page incident description'],
            'started_at' => [nil, '2023-06-21T08:35:26Z'],
            'sp_services' => {
              'added' => [
                {
                  'id' => 123,
                  'external_display_id' => 12345,
                  'display_name' => 'Status page service 1',
                  'status' => 20
                },
                {
                  'id' => 124,
                  'external_display_id' => 12346,
                  'display_name' => 'Status page service 2',
                  'status' => 30
                }
              ]
            },
            'user_id' => [nil, 5678],
            'status' => [nil, 1],
            'type' => [nil, 'Incident'],
            'created_at' => [nil, '2023-06-21T08:35:26Z'],
            'updated_at' => [nil, '2023-06-21T08:35:26Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_create')
      end

      def construct_sp_incident_update(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'display_id' => 123,
            'title' => 'status page incident title updated',
            'description' => 'status page incident description updated',
            'started_at' => '2023-06-21T08:35:26Z',
            'ended_at' => '2023-06-21T09:41:56Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T09:41:56Z',
            'user_id' => 5678,
            'status' => 2
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {
            'title' => ['status page incident title', 'status page incident title updated'],
            'description' => ['status page incident description', 'status page incident description updated'],
            'started_at' => ['2023-06-21T08:35:26Z', '2023-06-21T08:45:26Z'],
            'ended_at' => ['2023-06-21T09:31:56Z', '2023-06-21T09:41:56Z'],
            'updated_at' => ['2023-06-21T08:35:26Z', '2023-06-21T09:41:56Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_update')
      end

      def construct_sp_incident_update_with_services(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'display_id' => 123,
            'title' => 'status page incident title',
            'description' => 'status page incident description',
            'started_at' => '2023-06-21T08:35:26Z',
            'ended_at' => '2023-06-21T09:41:56Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T09:41:56Z',
            'user_id' => 5678,
            'status' => 2
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {
            'status' => [1, 2],
            'sp_services' => {
              'updated' => [
                {
                  'id' => 123,
                  'external_display_id' => 12345,
                  'display_name' => 'Status page service 1',
                  'status' => 10
                },
                {
                  'id' => 124,
                  'external_display_id' => 12346,
                  'display_name' => 'Status page service 2',
                  'status' => 10
                }
              ],
              'removed' => [
                {
                  'id' => 125,
                  'external_display_id' => 12347,
                  'display_name' => 'Status page service 3',
                  'status' => 10
                }
              ]
            },
            'updated_at' => ['2023-06-21T08:35:26Z', '2023-06-21T09:41:56Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_update')
      end

      def construct_sp_incident_destroy(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'display_id' => 123,
            'title' => 'status page incident title',
            'description' => 'status page incident description',
            'started_at' => '2023-06-21T08:35:26Z',
            'ended_at' => '2023-06-21T09:41:56Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T09:41:56Z',
            'user_id' => 5678,
            'status' => 2
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {}
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_destroy')
      end

      def construct_sp_incident_system_destroy(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'display_id' => 123,
            'title' => 'status page incident title',
            'description' => 'status page incident description',
            'started_at' => '2023-06-21T08:35:26Z',
            'ended_at' => '2023-06-21T09:41:56Z',
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T09:41:56Z',
            'user_id' => 5678,
            'status' => 2
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            }
          },
          'changes' => {}
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_destroy')
      end

      def construct_sp_incident_update_create(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'message' => 'status page incident update message',
            'posted_on' => '2023-06-21T08:35:26Z',
            'user_id' => 5678,
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T08:35:26Z'
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            },
            'sp_incident' => {
              'id' => 1234,
              'display_id' => 123,
              'title' => 'status page incident title',
              'status' => 2
            }
          },
          'changes' => {
            'id' => [nil, 123],
            'incident_id' => [nil, 1234],
            'user_id' => [nil, 5678],
            'status_page_id' => [nil, 1],
            'account_id' => [nil, 1],
            'message' => [nil, 'status page incident update message'],
            'posted_on' => [nil, '2023-06-21T08:35:26Z'],
            'created_at' => [nil, '2023-06-21T08:35:26Z'],
            'updated_at' => [nil, '2023-06-21T08:35:26Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_update_create')
      end

      def construct_sp_incident_update_update(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'message' => 'status page incident update message',
            'posted_on' => '2023-06-21T08:35:26Z',
            'user_id' => 5678,
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T09:41:56Z'
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            },
            'sp_incident' => {
              'id' => 1234,
              'display_id' => 123,
              'title' => 'status page incident title',
              'status' => 2
            }
          },
          'changes' => {
            'message' => ['status page incident update message', 'status page incident update message updated'],
            'posted_on' => ['2023-06-21T08:35:26Z', '2023-06-21T09:41:56Z'],
            'updated_at' => ['2023-06-21T08:35:26Z', '2023-06-21T09:41:56Z']
          }
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_update_update')
      end

      def construct_sp_incident_update_destroy(status_page_id:, actor_type: :agent)
        content = {
          'event_info' => { 'ip_address' => '127.0.0.1', 'status_page_account_id' => 1, 'message_uuid' => '65ff1813-40c9-45d7-8f21-46b0de078969' },
          'properties' => {
            'id' => 123,
            'message' => 'status page incident update message',
            'posted_on' => '2023-06-21T08:35:26Z',
            'user_id' => 5678,
            'created_at' => '2023-06-21T08:35:26Z',
            'updated_at' => '2023-06-21T08:35:26Z'
          },
          'associations' => {
            'status_page' => {
              'id' => status_page_id,
              'workspace_id' => 2
            },
            'ticket' => {
              'id' => 12345678,
              'display_id' => 12345
            },
            'sp_incident' => {
              'id' => 1234,
              'display_id' => 123,
              'title' => 'status page incident title',
              'status' => 2
            }
          },
          'changes' => {}
        }
        construct_sp_activity_response(actor_payload(actor_type), content, 'sp_incident_update_destroy')
      end

      def system_actor
        { 'id': '0', 'name': 'System', 'type': 1 }
      end

      def agent_actor
        { 'id': @agent.id, 'name': @agent.name, 'type': 0 }
      end

      def agent_with_system_actor
        { 'id': @agent.id, 'name': @agent.name, 'type': 1 }
      end

      def actor_payload(actor_type)
        case actor_type
        when :agent
          agent_actor
        when :system
          system_actor
        when :agent_with_system_name
          agent_actor.tap do |hsh|
            hsh[:name] = 'System'
          end
        else
          agent_with_system_actor
        end
      end
    end
  end
end
