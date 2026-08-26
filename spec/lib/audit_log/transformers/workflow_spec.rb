# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::Workflow do
  it 'mixes in ReaderNodeTransformer' do
    mod = ActivitiesLog::Transformers::Modules::ReaderNodeTransformer
    expect(described_class.included_modules).to include(mod)
    expect(described_class.ancestors).to include(mod)
    expect(described_class.allocate).to respond_to(:workflow_reader_update)
  end

  context 'audit logs changes transform' do
    let(:reader_audit_entry) do
      {
        content: {
          type: 'workflow',
          properties: {
            node_type: :reader,
            module_type: 'ticket',
            workflow_type: 1,
            id: 99,
            name: 'Reader WF',
            node_name: 'R1'
          },
          changes: { evaluate_type: [nil, 'ticket'] }
        },
        action: 'update',
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: 123, type: 0, name: 'John Doe' }
      }
    end

    it 'reader node update omits changes when er_wf_reader_audit_log is disabled' do
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(false)
      result = AuditLog::Transformers::Workflow.new(reader_audit_entry).safe_send(:transform)
      expect(result[:changes]).to be_nil
    end

    it 'reader node update includes humanized changes when er_wf_reader_audit_log is enabled' do
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
      result = AuditLog::Transformers::Workflow.new(reader_audit_entry).safe_send(:transform)
      expect(result[:changes]).to be_a(Array)
      expect(result[:changes].join).to include('R1')
    end

    it 'non-reader node update includes audit changes' do
      entry = {
        content: {
          type: 'workflow',
          properties: { node_type: :condition, module_type: 'ticket', workflow_type: 1, id: 1, name: 'WF' },
          changes: { key: 'value' }
        },
        action: 'update',
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: 123, type: 0, name: 'John Doe' }
      }
      instance = AuditLog::Transformers::Workflow.new(entry)
      allow(instance).to receive(:workflow_condition_update).and_return({ content: '<p>cond</p>', sub_contents: [] })
      result = instance.safe_send(:transform)
      expect(result[:changes]).not_to be_empty
    end
  end

  context 'Restore deleted Workflow' do
    it 'should get permenantly deleted info' do
      entry = {
        content: {
          properties: {},
          changes: {}
        },
        action: 'destroy',
        timestamp: Time.now.utc.iso8601(3),
        actor: { id: 123, type: 'User', name: 'John Doe' }
      }
      test_instance = AuditLog::Transformers::Workflow.new(entry)
      test_instance.instance_variable_set('@workflow', {})
      result = test_instance.safe_send(:humanize_state_changes, entry[:content][:changes])
      expect(result.first).to eq('<p>Deleted workflow permanently</p>')
    end

    it 'should get only deleted info in delete payload if flag enabled' do
      entry = {
        content: {
          properties: {},
          changes: { name: %w[test test_renamed], deleted: [false, true], status: [1, 2] }
        },
        action: 'update',
        timestamp: Time.now.utc.iso8601(3),
        actor: { id: 123, type: 'User', name: 'John Doe' }
      }
      test_instance = AuditLog::Transformers::Workflow.new(entry)
      test_instance.instance_variable_set('@workflow', {})
      result = test_instance.safe_send(:humanize_state_changes, entry[:content][:changes])
      expect(result.count).to eq(3)
      expect(result.first).to eq('<p>Deleted workflow (moved to Trash)</p>')
      expect(result.second).to eq('<div>Renamed workflow from "test" to "test_renamed"</div>')
      expect(result.third).to eq('<p>Deactivated workflow</p>')

      entry = {
        content: {
          properties: {},
          changes: { name: %w[test test_renamed], deleted: [false, true] }
        },
        action: 'update',
        timestamp: Time.now.utc.iso8601(3),
        actor: { id: 123, type: 'User', name: 'John Doe' }
      }
      test_instance = AuditLog::Transformers::Workflow.new(entry)
      test_instance.instance_variable_set('@workflow', {})
      test_instance.instance_variable_set('@entry', entry)

      expect(test_instance.safe_send(:action_name)).to eq('Deleted')
      result = test_instance.safe_send(:humanize_state_changes, entry[:content][:changes])
      expect(result.first).to eq('<p>Deleted workflow (moved to Trash)</p>')
      expect(result.second).to eq('<div>Renamed workflow from "test" to "test_renamed"</div>')
      expect(result.count).to eq(2)
    end
  end
end

describe '#transform' do
  let(:valid_entry_with_empty_changes) do
    {
      content: {
        type: "workflow",
        properties: { node_type: "event" },
        changes: []
      }
    }
  end

  let(:object) { AuditLog::Transformers::Workflow.new(valid_entry_with_empty_changes) }

  context 'when entry is a workflow with empty changes' do
    it 'skips transform and returns nil or expected output' do
      result = object.transform
      expect(result).to be_nil
    end

    it 'should skip transform for send_approval_mail format migration Via UI without changes(Dummy update)' do
      changes = {
        content: {
          type: 'workflow',
          properties: { node_type: 'event' },
          changes: { target_type: 'ticket' }
        }
      }
      obj = AuditLog::Transformers::Workflow.new(changes)
      expect(obj.safe_send(:skip_transform_audit_log?)).to be_truthy

      changes = {
        content: {
          type: 'workflow',
          properties: { node_type: 'event' },
          changes: { target_type: 'ticket', status: [1, 2] }
        }
      }
      obj = AuditLog::Transformers::Workflow.new(changes)
      expect(obj.safe_send(:skip_transform_audit_log?)).to be_eql(false)
    end
  end

  context 'when entry is a workflow with non-empty changes' do
    it 'executes transform and returns a transformed result' do
      valid_entry_with_non_empty_changes =
        {
          content: {
            type: "workflow",
            properties: { node_type: "event" },
            changes: { key: 'value' }
          },
          action: 'update',
          timestamp: Time.now.utc.iso8601(3),
          actor:{id:123, type: 'User', name: 'John Doe'}
        }
      object.instance_variable_set(:@entry, valid_entry_with_non_empty_changes)
      object.instance_variable_set(:@actor, valid_entry_with_non_empty_changes[:actor])
      result = object.transform
      expect(result).to include(:time, :actor_type, :actor_id)
    end

    it 'includes is_object_linkable so workflow name is shown as hyperlink in audit logs (FS-233354)' do
      entry = {
        content: {
          type: 'workflow',
          properties: { id: 42, name: 'My Workflow', module_type: 'ticket', node_type: 'event', changes: {} },
          changes: { status: [1, 2] }
        },
        action: 'update',
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: 123, type: 'User', name: 'John Doe' }
      }
      transformer = AuditLog::Transformers::Workflow.new(entry)
      result = transformer.transform
      expect(result).to include(is_object_linkable: true)
    end
  end
end
