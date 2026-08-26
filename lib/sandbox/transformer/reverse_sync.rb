# frozen_string_literal: true
module Sandbox::Transformer::ReverseSync
  module WorkflowModelsOverrides
    def init_sync_ctx(record, record_class_name, rs_import_info)
      @id = record.id
      @mod = record_class_name
      @operation = Sandbox::Constants::OPERATION_ADDED if record.new_record?
      rs_import_info.each { |key, value| self.instance_variable_set("@#{key}", value.with_indifferent_access) }
    end

    def replace_account_id?(account, field_account_id)
      account.is_sandbox? && field_account_id == account.prod_account_id.to_s
    end

    def account_id_changed_name(account, field_name_parts)
      field_name_parts[0..-2].push(account.id).join('_')
    end
  end

  class WorkflowTransformer < Sandbox::Transformer::WorkflowTransformer
    include WorkflowModelsOverrides

    def transform_rs_data(record, rs_import_info)
      init_sync_ctx(record, Sandbox::ModelConstants::WORKFLOW_MODEL, rs_import_info)
      attrs = ActsAsTenant.with_tenant(Account.current) do
        record_hash = record.attributes.deep_symbolize_keys.except(*Sandbox::Constants::FILTER_COLUMNS.map(&:to_sym))
        transform_workflow(record_hash)
      end
      attrs.each { |attr, value| record.safe_send("#{attr}=", value) }
    end
  end

  class WorkflowEventTransformer < Sandbox::Transformer::WorkflowTransformer
    include WorkflowModelsOverrides

    def transform_rs_data(record, rs_import_info)
      init_sync_ctx(record, Sandbox::ModelConstants::WORKFLOW_EVENT_MODEL, rs_import_info)
      attrs = ActsAsTenant.with_tenant(Account.current) do
        record_hash = record.attributes.deep_symbolize_keys.except(*Sandbox::Constants::FILTER_COLUMNS.map(&:to_sym))
        transform_event_data(record_hash)
      end
      attrs.each { |attr, value| record.safe_send("#{attr}=", value) }
    end
  end

  class WorkflowNodeTransformer < Sandbox::Transformer::WorkflowTransformer
    include WorkflowModelsOverrides

    def transform_rs_data(record, rs_import_info)
      init_sync_ctx(record, Sandbox::ModelConstants::WORKFLOW_NODE_MODEL, rs_import_info)
      attrs = ActsAsTenant.with_tenant(Account.current) do
        record_hash = record.attributes.deep_symbolize_keys.except(*Sandbox::Constants::FILTER_COLUMNS.map(&:to_sym))
        transform_node_data(record_hash)
      end
      attrs.each { |attr, value| record.safe_send("#{attr}=", value) }
    end
  end
end
