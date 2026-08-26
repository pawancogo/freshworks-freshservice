# frozen_string_literal: true

module Ams
  module AuditLogsHelper
    def mock_alert_form_field_hypertail_response_create(persist_value = nil)
      field_options = { workspace_id: 1 }
      field_options[:persist] = persist_value.to_s unless persist_value.nil?

      { data: { actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721894809424, object: { type: 'alertformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_test_single_line_31', parent_id: nil, column_name: 'cf_str07', field_type: 'custom_dropdown', label: 'test_single_line_31', id: 'dc1e8e34-5579-4dc2-a0f1-276e3db63b4e', field_options: field_options, workspace_display_id: 1, ip_address: '127.0.0.1', default: false, created_at: '2024-07-25 08:06:49', required: true, updated_at: '2024-07-25 08:06:49', form_id: 12, deleted: false }, type: 'alertformfield' }, action: 'create' } }
    end

    def mock_alert_form_field_hypertail_response_update(changes = nil)
      field_options = { workspace_id: 1 }
      field_options[:persist] = changes[:persist][1].to_s if changes[:persist] && changes[:persist].is_a?(Array)

      { data: { actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721989318341, object: { type: 'alertformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: changes, properties: { actor: { name: 'Nikhil' }, name: 'test single line 31', parent_id: nil, column_name: 'cf_str06', field_type: 'custom_text', label: 'test single line 32', id: '0d696e45-8d5f-4df2-a36f-151e8d3c85d5', field_options: field_options, workspace_display_id: 1, ip_address: '127.0.0.1', default: false, created_at: '2024-07-24 09:45:28', required: true, updated_at: '2024-07-26 10:21:57', form_id: 12, deleted: false }, type: 'alertformfield' }, action: 'update' } }
    end

    def mock_alert_form_field_hypertail_response_destroy
      {
        data: {
          actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1722324817184, object: { type: 'alertformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_test_single_line_31', parent_id: nil, column_name: 'cf_str06', field_type: 'custom_text', label: 'test single line 32', id: '0d696e45-8d5f-4df2-a36f-151e8d3c85d5', field_options: { im_api_name: 'Default Alert Form::cf_test_single_line_31' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-24 09:45:28', required: true, updated_at: '2024-07-30 07:33:36', form_id: 12, deleted: true }, type: 'alertformfield' }, action: 'destroy'
        }
      }
    end

    def mock_service_health_status_hypertail_response_update(changes = {})
      {
        data: {
          actor: { name: 'System', id: '0', type: '0' },
          timestamp: 1771465599273,
          object: { type: 'services', workspace_display_id: 2 },
          account_id: '99887766563',
          content: {
            type: 'service_health',
            associations: {},
            system_changes: {},
            changes: changes,
            properties: {
              actor: { name: 'System' },
              workspace_display_id: 2,
              id: 1,
              label: 'Healthy',
              name: 'healthy',
              enabled: true,
              service_health_status_rule: {},
              updated_at: '2026-02-19T01:46:36Z',
              created_at: '2026-02-19T01:46:33Z',
              ip_address: nil
            }
          },
          action: 'update'
        }
      }
    end
  end
end
