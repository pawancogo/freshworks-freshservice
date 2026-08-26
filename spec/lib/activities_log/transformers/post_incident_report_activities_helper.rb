# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module PostIncidentReportActivitiesHelper
      def construct_pir_activity_response(actor, content, payload_type)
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

      def construct_pir_create(display_id: 18, subject: 'Skysolver is down!')
        content = {
          "event_info": {
            "ip_address": "127.0.0.1",
            "message_uuid": "f10e20aa-57db-4055-a208-8d95929eb6c3",
            "ticket_display_id": 100
          },
          "properties": {
            "id": 16,
            "created_at": "2023-08-03T16:24:43+05:30",
            "updated_at": "2023-08-03T16:24:43+05:30",
            "display_id": display_id,
            "subject": subject,
            "created_by": 1,
            "ticket_id": 100,
            "state": {
              "id": 1,
              "name": "Draft"
            },
            "workspace_id": 2
          },
          "associations": {
            "ticket": {
              "id": 109,
              "display_id": 109,
              "human_display_id": "#INC-109"
            }
          }
        }
        construct_pir_activity_response(agent_actor, content, 'post_incident_report_create')
      end

      def construct_pir_update(display_id: 18, state_change: false, subject: 'Skysolver is down!', subject_change: true, approval_status_change: false)
        content = {
          "event_info": {
            "ip_address": "127.0.0.1",
            "message_uuid": "f10e20aa-57db-4055-a208-8d95929eb6c3",
            "ticket_display_id": 100
          },
          "properties": {
            "id": 16,
            "created_at": "2023-08-03T16:24:43+05:30",
            "updated_at": "2023-08-03T16:24:43+05:30",
            "display_id": display_id,
            "subject": subject,
            "created_by": 1,
            "ticket_id": 100,
            "state": {
              "id": 2,
              "name": "In review"
            },
            "workspace_id": 2
          },
          "changes": {
            "model_changes": {
              "updated_at": [
                "2023-08-03T16:24:43+05:30",
                "2023-08-03T16:27:06+05:30"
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

        # Add subject change if requested
        if subject_change
          content[:changes][:model_changes][:subject] = [
            "Skysolver is down!",
            "Skysolver is down! - Updating Content"
          ]
        end

        # Add state change if requested
        content[:changes][:model_changes][:state] = %w[draft in_review] if state_change

        # Add approval status change if requested
        if approval_status_change
          content[:properties][:approval_status] = {
            "id": 2,
            "name": "Approved"
          }
          content[:changes][:model_changes][:approval_status] = %w[requested approved]
        end

        construct_pir_activity_response(agent_actor, content, 'post_incident_report_update')
      end

      def construct_pir_destroy(actor: agent_actor, subject: 'Skysolver is down!')
        content = {
          "event_info": {
            "ip_address": "127.0.0.1",
            "message_uuid": "4cb2641d-9a5d-441c-949d-fa0f8f11a343",
            "ticket_display_id": 100
          },
          "properties": {
            "id": 16,
            "created_at": "2023-08-03T16:24:43+05:30",
            "updated_at": "2023-08-03T16:27:06+05:30",
            "display_id": 18,
            "subject": subject,
            "created_by": 1,
            "ticket_id": 100,
            "state": 1,
            "workspace_id": 2
          },
          "changes": {
            "model_changes": {}
          },
          "associations": {}
        }
        construct_pir_activity_response(actor, content, 'post_incident_report_destroy')
      end
    end
  end
end
