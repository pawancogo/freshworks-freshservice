# frozen_string_literal: true
module Sandbox
  module ActivationMigration
    SYSTEM_USER_ID = 0

    def activation_migration
      Account.current.all_workflows.where(status: [Workflow::STATES[:active], Workflow::STATES[:inactive]]).find_each(batch_size: 300) do |item|
        update_activated_info(item)
        push_wf_data_to_central(item, 'workflow_sync')
      end
    end

    def push_wf_data_to_central(item, payload)
      options = { payload_type: payload, meta: { 'source' => 'search' } }
      payload = item.collect_properties_v2(options)
      payload = merge_activation_info(item, payload)
      payload[:event_uuid] = item.event_uuid || item.generate_event_id
      payload = { params: payload, version: 2 }
      FreshPipeReSync.new.perform(payload)
    end

    def merge_activation_info(workflow, payload)
      payload[:central_properties][:activated_at] = workflow.activated_at
      payload[:central_properties][:deactivated_at] = workflow.deactivated_at
      payload[:central_properties][:activated_by] = workflow.activated_by
      payload[:central_properties][:deactivated_by] = workflow.deactivated_by
      payload
    end

    def update_activated_info(obj)
      case obj.status
      when Workflow::STATES[:active]
        obj.update_columns(activated_by: User.current&.id || obj.last_updated_user_id || SYSTEM_USER_ID, activated_at: obj.updated_at)
      when Workflow::STATES[:inactive]
        obj.update_columns(deactivated_by: User.current&.id || obj.last_updated_user_id || SYSTEM_USER_ID, deactivated_at: obj.updated_at)
      end
    end
  end
end
