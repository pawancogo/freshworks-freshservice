# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::Workflow, type: :unit do
  let(:timestamp) { Time.current.to_i * 1000 }
  let(:actor) { { id: 123, type: 'User', name: 'John Doe' } }
  let(:base_entry) do
    {
      timestamp: timestamp,
      actor: actor,
      action: 'update',
      content: {
        type: 'workflow',
        properties: {
          id: 1,
          name: 'Test Workflow',
          module_type: 'ticket',
          workflow_type: 1,
          node_type: nil
        },
        changes: {}
      }
    }
  end

  let(:subject) { described_class.new(base_entry) }

  before do
    # Mock global dependencies
    allow(Time.zone).to receive(:at).and_return(Time.current)
    allow(Account).to receive(:current).and_return(double('account', er_wf_reader_audit_log?: true))
    allow(I18n).to receive(:t).and_return('Translated text')

    # Mock Workflow constants
    stub_const('Workflow::TYPES', { subflow: 5, event_based: 1, scheduled: [3, 4] })

    # Mock parent class methods
    allow(subject).to receive(:formated_date).and_return('2023-01-01 12:00:00')
    allow(subject).to receive(:fill_system).and_return('System User')
    allow(subject).to receive(:object_name).and_return('Test Object')
    allow(subject).to receive(:ip_address).and_return('127.0.0.1')
    allow(subject).to receive(:workspace_obj).and_return({ workspace_id: 1 })
    allow(subject).to receive(:freshworks_support_label).and_return('')
  end

  describe '#initialize' do
    it 'initializes with entry and options' do
      options = { test: 'value' }
      transformer = described_class.new(base_entry, options)

      expect(transformer.humanized_changes).to eq([])
      expect(transformer.instance_variable_get(:@action)).to eq('update')
    end

    it 'inherits from Base class properly' do
      expect(subject).to be_a(AuditLog::Transformers::Base)
      expect(subject.instance_variable_get(:@entry)).to eq(base_entry)
      expect(subject.instance_variable_get(:@actor)).to eq(actor)
    end
  end

  describe '#transform' do
    context 'when skip_transform_audit_log? returns true' do
      before do
        allow(subject).to receive(:skip_transform_audit_log?).and_return(true)
      end

      it 'returns nil' do
        expect(subject.transform).to be_nil
      end
    end

    context 'when skip_transform_audit_log? returns false' do
      before do
        allow(subject).to receive(:skip_transform_audit_log?).and_return(false)
        allow(subject).to receive(:object_type).and_return('ticket_workflow')
        allow(subject).to receive(:action_name).and_return('Updated')
        allow(subject).to receive(:view_log).and_return(true)
        allow(subject).to receive(:transform_description).and_return(['Change description'])
        allow(subject).to receive(:get_color).and_return('update')
      end

      it 'returns transformed data hash' do
        result = subject.transform

        expect(result).to be_a(Hash)
        expect(result).to include(
          :time, :actor_type, :actor_id, :actor_name, :object_type,
          :object_id, :object_name, :action, :ip_address, :view_log,
          :changes, :color_flag, :workspace, :freshworks_support_label
        )
      end

      it 'transforms timestamp correctly' do
        subject.transform
        expect(subject).to have_received(:formated_date).with(
          anything, { include_year: true }
        )
      end

      it 'converts actor type to integer' do
        result = subject.transform
        expect(result[:actor_type]).to eq(0) # 'User'.to_i
      end

      it 'uses properties id as object_id' do
        result = subject.transform
        expect(result[:object_id]).to eq(1)
      end
    end
  end

  describe '#skip_transform_audit_log?' do
    context 'when changes is hash with only target_type key' do
      let(:entry_with_target_type) do
        base_entry.merge(
          content: base_entry[:content].merge(
            changes: { target_type: 'ticket' }
          )
        )
      end

      it 'returns true' do
        transformer = described_class.new(entry_with_target_type)
        expect(transformer.send(:skip_transform_audit_log?)).to be true
      end
    end

    context 'when entry is workflow with event node_type and empty changes' do
      let(:entry_with_empty_changes) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(node_type: 'event'),
            changes: []
          )
        )
      end

      it 'returns true' do
        transformer = described_class.new(entry_with_empty_changes)
        expect(transformer.send(:skip_transform_audit_log?)).to be true
      end
    end

    context 'when entry has non-empty changes' do
      let(:entry_with_changes) do
        base_entry.merge(
          content: base_entry[:content].merge(
            changes: { name: %w[old new] }
          )
        )
      end

      it 'returns false' do
        transformer = described_class.new(entry_with_changes)
        expect(transformer.send(:skip_transform_audit_log?)).to be false
      end
    end

    context 'when entry type is not workflow' do
      let(:entry_not_workflow) do
        base_entry.merge(
          content: base_entry[:content].merge(type: 'user')
        )
      end

      it 'returns false' do
        transformer = described_class.new(entry_not_workflow)
        expect(transformer.send(:skip_transform_audit_log?)).to be false
      end
    end
  end

  describe '#view_log' do
    context 'when view_log exists in changes' do
      before do
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            changes: { view_log: true, other: 'value' }
          )
        ))
      end

      it 'deletes and returns view_log value' do
        expect(subject.send(:view_log)).to be true
        # Verify it was deleted
        changes = subject.instance_variable_get(:@entry)[:content][:changes]
        expect(changes).not_to have_key(:view_log)
        expect(changes).to have_key(:other)
      end
    end

    context 'when view_log does not exist in changes' do
      before do
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            changes: { other: 'value' }
          )
        ))
      end

      it 'returns false' do
        expect(subject.send(:view_log)).to be false
      end
    end
  end

  describe '#transform_description' do
    context 'when node_type is reader and er_wf_reader_audit_log? is false' do
      before do
        allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(false)
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(node_type: 'reader')
          )
        ))
      end

      it 'returns nil' do
        expect(subject.send(:transform_description)).to be_nil
      end
    end

    context 'when node_type is reader and er_wf_reader_audit_log? is true' do
      let(:reader_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(node_type: 'reader')
          )
        )
      end

      before do
        allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
        allow(subject).to receive(:get_node_changes).and_return(['node changes'])
        subject.instance_variable_set(:@entry, reader_entry)
      end

      it 'calls get_node_changes' do
        result = subject.send(:transform_description)
        expect(subject).to have_received(:get_node_changes).with(reader_entry, 'reader')
        expect(result).to eq(['node changes'])
      end
    end

    context 'when node_type is present (not reader)' do
      let(:condition_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(node_type: 'condition')
          )
        )
      end

      before do
        allow(subject).to receive(:get_node_changes).and_return(['node changes'])
        subject.instance_variable_set(:@entry, condition_entry)
      end

      it 'calls get_node_changes' do
        result = subject.send(:transform_description)
        expect(subject).to have_received(:get_node_changes).with(condition_entry, 'condition')
        expect(result).to eq(['node changes'])
      end
    end

    context 'when node_type is not present' do
      before do
        allow(subject).to receive(:humanize_state_changes).and_return(['state changes'])
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(node_type: nil),
            changes: { name: %w[old new] }
          )
        ))
      end

      it 'calls humanize_state_changes' do
        result = subject.send(:transform_description)
        expect(subject).to have_received(:humanize_state_changes).with({ name: %w[old new] })
        expect(result).to eq(['state changes'])
      end
    end
  end

  describe '#get_node_changes' do
    let(:node_type) { 'condition' }
    let(:changes) { base_entry }

    before do
      # Mock the workflow node update method directly without using send
      allow(subject).to receive(:workflow_condition_update).with(changes).and_return({
        content: 'Node content',
        sub_contents: ['Sub content 1', 'Sub content 2']
      })
      allow(subject).to receive(:get_title).with('update.title').and_return('Update title')
    end

    it 'calls the appropriate workflow node update method' do
      subject.send(:get_node_changes, changes, node_type)
      expect(subject).to have_received(:workflow_condition_update).with(changes)
    end

    it 'builds humanized_changes array' do
      result = subject.send(:get_node_changes, changes, node_type)
      expect(result).to eq(['Update title', 'Node content', 'Sub content 1', 'Sub content 2'])
    end

    it 'handles rescue when node update method fails' do
      allow(subject).to receive(:workflow_condition_update).with(changes).and_raise(StandardError)
      result = subject.send(:get_node_changes, changes, node_type)
      expect(result).to eq(['Update title'])
    end

    it 'resets humanized_changes before building' do
      subject.instance_variable_set(:@humanized_changes, ['old change'])
      subject.send(:get_node_changes, changes, node_type)
      expect(subject.humanized_changes).to eq(['Update title', 'Node content', ['Sub content 1', 'Sub content 2']])
    end
  end

  describe '#workflow_type' do
    before do
      allow(subject).to receive(:t).with('ticket_workflow').and_return('ticket_workflow')
      subject.instance_variable_set(:@workflow, { module_type: 'ticket' })
    end

    it 'returns parameterized workflow type with automators' do
      result = subject.send(:workflow_type)
      expect(result).to eq('ticket_automators')
    end

    it 'calls t method with correct key' do
      subject.send(:workflow_type)
      expect(subject).to have_received(:t).with('ticket_workflow')
    end
  end

  describe '@flow_type instance variable' do
    context 'when workflow_type equals subflow type' do
      let(:subflow_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(workflow_type: 5) # Workflow::TYPES[:subflow]
          )
        )
      end

      it 'sets @flow_type to subflow' do
        transformer = described_class.new(subflow_entry)
        expect(transformer.instance_variable_get(:@flow_type)).to eq('subflow')
      end
    end

    context 'when workflow_type does not equal subflow type' do
      let(:regular_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(workflow_type: 1)
          )
        )
      end

      it 'sets @flow_type to workflow' do
        transformer = described_class.new(regular_entry)
        expect(transformer.instance_variable_get(:@flow_type)).to eq('workflow')
      end
    end

    context 'when workflow_type is nil' do
      let(:nil_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(workflow_type: nil)
          )
        )
      end

      it 'sets @flow_type to workflow' do
        transformer = described_class.new(nil_entry)
        expect(transformer.instance_variable_get(:@flow_type)).to eq('workflow')
      end
    end
  end

  describe '#object_type' do
    before do
      subject.instance_variable_set(:@flow_type, 'workflow')
      subject.instance_variable_set(:@entry, base_entry.merge(
        content: base_entry[:content].merge(
          properties: base_entry[:content][:properties].merge(module_type: 'ticket')
        )
      ))
    end

    it 'combines module_type and flow_type' do
      result = subject.send(:object_type, base_entry[:content])
      expect(result).to eq('ticket_workflow')
    end

    it 'uses @flow_type instance variable' do
      subject.instance_variable_set(:@flow_type, 'subflow')
      result = subject.send(:object_type, base_entry[:content])
      expect(result).to eq('ticket_subflow')
    end
  end

  describe '#get_color' do
    context 'when action is destroy' do
      before do
        subject.instance_variable_set(:@action, 'destroy')
      end

      it 'returns delete' do
        expect(subject.send(:get_color)).to eq('delete')
      end
    end

    context 'when first_workflow is true' do
      before do
        subject.instance_variable_set(:@action, 'create')
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(first_workflow: true)
          )
        ))
      end

      it 'returns create' do
        expect(subject.send(:get_color)).to eq('create')
      end
    end

    context 'when neither destroy nor first_workflow' do
      before do
        subject.instance_variable_set(:@action, 'update')
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(first_workflow: false)
          )
        ))
      end

      it 'returns the action' do
        expect(subject.send(:get_color)).to eq('update')
      end
    end
  end

  describe '#action_name' do
    before do
      allow(I18n).to receive(:t).with('audit_log.transformer.action_type.delete').and_return('Deleted')
      allow(I18n).to receive(:t).with('audit_log.transformer.action_type.create').and_return('Created')
      allow(I18n).to receive(:t).with('audit_log.transformer.action_type.update').and_return('Updated')
    end

    context 'when deleted flag is present and true' do
      before do
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            changes: { deleted: [false, true] },
            properties: base_entry[:content][:properties].merge(first_workflow: false)
          )
        ))
      end

      it 'returns delete action name' do
        expect(subject.send(:action_name)).to eq('Deleted')
      end
    end

    context 'when first_workflow is true' do
      before do
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            changes: {},
            properties: base_entry[:content][:properties].merge(first_workflow: true)
          )
        ))
      end

      it 'returns create action name' do
        expect(subject.send(:action_name)).to eq('Created')
      end
    end

    context 'when neither deleted nor first_workflow' do
      before do
        subject.instance_variable_set(:@action, 'update')
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            changes: {},
            properties: base_entry[:content][:properties].merge(first_workflow: false)
          )
        ))
      end

      it 'returns action-specific translation' do
        expect(subject.send(:action_name)).to eq('Updated')
      end
    end
  end

  describe '#t (private translation method)' do
    let(:key) { 'update.title' }
    let(:options) { { automator_type: 'workflow' } }

    before do
      allow(I18n).to receive(:t).with("audit_log.workflow.#{key}", **options).and_return('Translated')
    end

    it 'calls I18n.t with prefixed key and options' do
      result = subject.send(:t, key, options)
      expect(I18n).to have_received(:t).with("audit_log.workflow.#{key}", **options)
      expect(result).to eq('Translated')
    end

    it 'works with empty options' do
      allow(I18n).to receive(:t).with("audit_log.workflow.#{key}").and_return('Translated')
      result = subject.send(:t, key)
      expect(result).to eq('Translated')
    end
  end

  describe '#humanize_state_changes' do
    before do
      allow(subject).to receive(:t).and_return('Translated text')
      allow(subject).to receive(:get_title).and_return('Title')
      subject.instance_variable_set(:@flow_type, 'workflow')
      subject.instance_variable_set(:@workflow, {})
      subject.instance_variable_set(:@humanized_changes, [])
    end

    context 'when action is update' do
      before do
        subject.instance_variable_set(:@action, 'update')
      end

      context 'when deleted flag is true' do
        let(:changes) { { deleted: [false, true], name: %w[old new] } }

        before do
          allow(subject).to receive(:name_desc_changes)
          allow(subject).to receive(:status_change)
        end

        it 'handles trashed workflow' do
          subject.send(:humanize_state_changes, changes)
          expect(subject).to have_received(:name_desc_changes).with(changes)
          expect(subject.instance_variable_get(:@action)).to eq('destroy')
        end
      end

      context 'when changes are blank' do
        let(:changes) { {} }

        it 'returns update title only' do
          allow(subject).to receive(:get_title).with('update.title').and_return('Update Title')
          result = subject.send(:humanize_state_changes, changes)
          expect(result).to eq(['Update Title'])
        end
      end

      context 'when changes are present' do
        let(:changes) { { name: %w[old new], description: ['old desc', 'new desc'] } }

        before do
          allow(subject).to receive(:update_changes)
        end

        it 'calls update_changes' do
          subject.send(:humanize_state_changes, changes)
          expect(subject).to have_received(:update_changes).with(changes)
        end
      end
    end

    context 'when action is destroy' do
      before do
        subject.instance_variable_set(:@action, 'destroy')
        allow(subject).to receive(:get_title).with('permanent_delete').and_return('Permanently Deleted')
      end

      it 'adds permanent delete title' do
        subject.send(:humanize_state_changes, {})
        expect(subject.humanized_changes).to include('Permanently Deleted')
      end
    end
  end

  describe '#name_desc_changes' do
    let(:changes) do
      {
        name: ['old name', 'new name'],
        description: ['old desc', 'new desc']
      }
    end

    before do
      allow(subject).to receive(:get_value).and_return('Value change')
      subject.instance_variable_set(:@humanized_changes, [])
    end

    it 'processes name changes when present and not blank' do
      subject.send(:name_desc_changes, changes)
      expect(subject).to have_received(:get_value).with(:name, 'old name', 'new name')
    end

    it 'processes description changes when old or new is not blank' do
      subject.send(:name_desc_changes, changes)
      expect(subject).to have_received(:get_value).with(:description, 'old desc', 'new desc')
    end

    it 'skips name changes when old value is blank' do
      changes[:name] = ['', 'new name']
      subject.send(:name_desc_changes, changes)
      expect(subject).not_to have_received(:get_value).with(:name, '', 'new name')
    end

    it 'processes description when either old or new is not blank' do
      changes[:description] = ['', 'new desc']
      subject.send(:name_desc_changes, changes)
      expect(subject).to have_received(:get_value).with(:description, '', 'new desc')
    end
  end

  describe '#get_asset_type' do
    before do
      allow(subject).to receive(:get_value).and_return('Asset type change')
      subject.instance_variable_set(:@workflow, { module_type: 'configitem' })
      subject.instance_variable_set(:@humanized_changes, [])
    end

    context 'when module_type is configitem and asset_type changes' do
      let(:changes) { { asset_type: %w[old_type new_type] } }

      it 'processes asset_type change' do
        subject.send(:get_asset_type, changes)
        expect(subject).to have_received(:get_value).with(:asset_type, 'old_type', 'new_type')
      end
    end

    context 'when module_type is not configitem' do
      let(:changes) { { asset_type: %w[old_type new_type] } }

      before do
        subject.instance_variable_set(:@workflow, { module_type: 'ticket' })
      end

      it 'does not process asset_type change' do
        subject.send(:get_asset_type, changes)
        expect(subject).not_to have_received(:get_value)
      end
    end
  end

  describe '#get_task_parent' do
    before do
      allow(subject).to receive(:get_value).and_return('Task parent change')
      subject.instance_variable_set(:@workflow, { module_type: 'ittask' })
      subject.instance_variable_set(:@humanized_changes, [])
    end

    context 'when module_type is ittask and task_parent is present' do
      let(:changes) { { task_parent: 'parent_task' } }

      it 'processes task_parent change' do
        subject.send(:get_task_parent, changes)
        expect(subject).to have_received(:get_value).with(:task_parent, nil, 'parent_task')
      end
    end

    context 'when module_type is not ittask' do
      let(:changes) { { task_parent: 'parent_task' } }

      before do
        subject.instance_variable_set(:@workflow, { module_type: 'ticket' })
      end

      it 'does not process task_parent change' do
        subject.send(:get_task_parent, changes)
        expect(subject).not_to have_received(:get_value)
      end
    end
  end

  describe '#update_changes' do
    let(:changes) do
      {
        status: [1, 2],
        name: %w[old new],
        position: [1, 2],
        deleted: [false, true]
      }
    end

    before do
      allow(subject).to receive(:status_change)
      allow(subject).to receive(:name_desc_changes)
      allow(subject).to receive(:get_title).and_return('Position change')
      allow(subject).to receive(:get_asset_type)
      allow(subject).to receive(:deleted_changes)
      subject.instance_variable_set(:@workflow, { first_workflow: false })
      subject.instance_variable_set(:@humanized_changes, [])
    end

    it 'calls status_change when status changes' do
      subject.send(:update_changes, changes)
      expect(subject).to have_received(:status_change).with(changes)
    end

    it 'calls name_desc_changes unless first_workflow or status inactive' do
      subject.send(:update_changes, changes)
      expect(subject).to have_received(:name_desc_changes).with(changes)
    end

    it 'processes position changes' do
      subject.send(:update_changes, changes)
      expect(subject).to have_received(:get_title).with(:position, changes)
    end

    it 'calls get_asset_type' do
      subject.send(:update_changes, changes)
      expect(subject).to have_received(:get_asset_type).with(changes)
    end

    it 'calls deleted_changes when deleted is present' do
      subject.send(:update_changes, changes)
      expect(subject).to have_received(:deleted_changes).with(changes)
    end
  end

  describe '#get_title' do
    before do
      allow(subject).to receive(:t).and_return('Translated title')
      subject.instance_variable_set(:@flow_type, 'workflow')
      subject.instance_variable_set(:@entry, base_entry.merge(
        content: base_entry[:content].merge(
          properties: base_entry[:content][:properties].merge(sandbox_sync: false)
        )
      ))
    end

    context 'when title is position' do
      let(:changes) { { position: [1, 2] } }

      it 'returns position-specific translation with old and new values' do
        subject.send(:get_title, :position, changes)
        expect(subject).to have_received(:t).with(
          'update.position',
          hash_including(old_position: 1, new_position: 2, sandbox: '')
        )
      end
    end

    context 'when title is not position' do
      it 'returns general translation with sandbox and automator_type' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with('update.title', hash_including(sandbox: '', automator_type: 'workflow')).and_return('Translated title')

        subject.send(:get_title, 'update.title')
        expect(subject).to have_received(:t).with(
          'update.title',
          hash_including(sandbox: '', automator_type: 'workflow')
        )
      end
    end

    context 'when sandbox_sync is true' do
      before do
        subject.instance_variable_set(:@entry, base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(sandbox_sync: true)
          )
        ))
        allow(subject).to receive(:t).with('sandbox').and_return('Sandbox')
      end

      it 'includes sandbox text' do
        subject.send(:get_title, 'update.title')
        expect(subject).to have_received(:t).with('sandbox')
      end
    end
  end

  describe '#get_activated_based_on_wf_type' do
    context 'when @flow_type is subflow' do
      before do
        subject.instance_variable_set(:@flow_type, 'subflow')
      end

      it 'returns update.published' do
        expect(subject.send(:get_activated_based_on_wf_type)).to eq('update.published')
      end
    end

    context 'when @flow_type is not subflow' do
      before do
        subject.instance_variable_set(:@flow_type, 'workflow')
      end

      it 'returns update.activated' do
        expect(subject.send(:get_activated_based_on_wf_type)).to eq('update.activated')
      end
    end
  end

  describe '#status_change' do
    let(:changes) { { status: %w[inactive active] } }

    before do
      allow(subject).to receive(:get_title).and_return('Status title')
      allow(subject).to receive(:get_value).and_return('Description change')
      allow(subject).to receive(:get_activated_based_on_wf_type).and_return('update.activated')
      allow(subject).to receive(:get_task_parent)
      subject.instance_variable_set(:@entry, base_entry.merge(
        content: base_entry[:content].merge(
          properties: base_entry[:content][:properties].merge(description: 'Test description')
        )
      ))
      subject.instance_variable_set(:@humanized_changes, [])
    end

    context 'when first_workflow is true' do
      before do
        subject.instance_variable_set(:@workflow, { first_workflow: true })
      end

      it 'adds activated title and description' do
        subject.send(:status_change, changes)
        expect(subject).to have_received(:get_title).with('update.activated')
        expect(subject).to have_received(:get_value).with(:description, nil, 'Test description')
        expect(subject).to have_received(:get_task_parent).with(changes)
      end
    end

    context 'when first_workflow is false and status becomes active' do
      before do
        subject.instance_variable_set(:@workflow, { first_workflow: false })
      end

      it 'adds activated title' do
        subject.send(:status_change, changes)
        expect(subject).to have_received(:get_title).with('update.activated')
      end
    end

    context 'when first_workflow is false and status becomes inactive' do
      let(:changes) { { status: %w[active inactive] } }

      before do
        subject.instance_variable_set(:@workflow, { first_workflow: false })
        allow(subject).to receive(:get_title).with('update.deactivated').and_return('Deactivated')
      end

      it 'adds deactivated title' do
        subject.send(:status_change, changes)
        expect(subject).to have_received(:get_title).with('update.deactivated')
      end
    end
  end

  describe '#deleted_changes' do
    before do
      subject.instance_variable_set(:@flow_type, 'workflow')
      subject.instance_variable_set(:@humanized_changes, [])
    end

    context 'when deleted flag is true' do
      let(:changes) { { deleted: [false, true] } }

      it 'adds trashed message' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with('update.trashed', { automator_type: 'workflow' }).and_return('Deleted message')

        subject.send(:deleted_changes, changes)
        expect(subject).to have_received(:t).with('update.trashed', { automator_type: 'workflow' })
      end
    end

    context 'when deleted flag is false' do
      let(:changes) { { deleted: [true, false] } }

      it 'adds restored message' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with('update.restored', { automator_type: 'workflow' }).and_return('Restored message')

        subject.send(:deleted_changes, changes)
        expect(subject).to have_received(:t).with('update.restored', { automator_type: 'workflow' })
      end
    end
  end

  describe '#get_value' do
    let(:key) { :name }
    let(:old_val) { 'old value' }
    let(:new_val) { 'new value' }

    before do
      subject.instance_variable_set(:@flow_type, 'workflow')
      allow(I18n).to receive(:t).with('none').and_return('None')
    end

    context 'when old_val is blank' do
      let(:old_val) { '' }

      it 'returns create message' do
        allow(subject).to receive(:t).with('create.name', { name: 'new value' }).and_return('Change message')

        subject.send(:get_value, key, old_val, new_val)
        expect(subject).to have_received(:t).with('create.name', { name: 'new value' })
      end
    end

    context 'when old_val is present' do
      it 'returns update message' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with(
          'update.name',
          {
            automator_type: 'workflow',
            old_name: 'old value',
            new_name: 'new value'
          }
        ).and_return('Change message')

        subject.send(:get_value, key, old_val, new_val)
        expect(subject).to have_received(:t).with(
          'update.name',
          {
            automator_type: 'workflow',
            old_name: 'old value',
            new_name: 'new value'
          }
        )
      end
    end

    context 'when new_val is blank' do
      let(:new_val) { '' }

      it 'uses "None" for new value' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with(
          'update.name',
          hash_including(new_name: 'None')
        ).and_return('Change message')

        subject.send(:get_value, key, old_val, new_val)
        expect(subject).to have_received(:t).with(
          'update.name',
          hash_including(new_name: 'None')
        )
      end
    end

    context 'when new_val is nil' do
      let(:new_val) { nil }

      it 'uses "None" for new value' do
        # Mock the nested t call for automator_type
        allow(subject).to receive(:t).with('update.workflow').and_return('workflow')
        allow(subject).to receive(:t).with(
          'update.name',
          hash_including(new_name: 'None')
        ).and_return('Change message')

        subject.send(:get_value, key, old_val, new_val)
        expect(subject).to have_received(:t).with(
          'update.name',
          hash_including(new_name: 'None')
        )
      end
    end
  end

  # Test included modules are properly included
  describe 'included modules' do
    it 'includes all required transformer modules' do
      expect(described_class.included_modules).to include(
        ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer,
        ActivitiesLog::Transformers::Modules::ReaderNodeTransformer,
        ActivitiesLog::Transformers::Modules::SubflowNodesTransformer,
        ActivitiesLog::Transformers::Modules::ConditionNodesTransformer,
        ActivitiesLog::Transformers::Modules::EventNodesTransformer,
        ActivitiesLog::Transformers::Modules::ActionNodesTransformer,
        ActivitiesLog::Transformers::Modules::ParserNodeTransformer,
        ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer,
        ActivitiesLog::Transformers::Modules::TimerNodeTransformer,
        ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer,
        ActivitiesLog::Transformers::Modules::OrchestrationNodeTransformer
      )
    end
  end

  # Test attr_accessor
  describe 'attr_accessor' do
    it 'has humanized_changes accessor' do
      expect(subject).to respond_to(:humanized_changes)
      expect(subject).to respond_to(:humanized_changes=)
    end
  end

  # Test inheritance
  describe 'inheritance' do
    it 'inherits from AuditLog::Transformers::Base' do
      expect(described_class.superclass).to eq(AuditLog::Transformers::Base)
    end
  end

  # Integration tests
  describe 'integration scenarios' do
    context 'workflow creation scenario' do
      let(:creation_entry) do
        base_entry.merge(
          action: 'create',
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(
              first_workflow: true,
              workflow_type: 1
            ),
            changes: { status: [nil, 'active'] }
          )
        )
      end

      it 'handles workflow creation properly' do
        transformer = described_class.new(creation_entry)
        allow(transformer).to receive(:skip_transform_audit_log?).and_return(false)
        allow(transformer).to receive(:formated_date).and_return('2023-01-01')
        allow(transformer).to receive(:fill_system).and_return('System')
        allow(transformer).to receive(:object_name).and_return('Test Workflow')
        allow(transformer).to receive(:ip_address).and_return('127.0.0.1')
        allow(transformer).to receive(:workspace_obj).and_return({})
        allow(transformer).to receive(:freshworks_support_label).and_return('')
        allow(transformer).to receive(:humanize_state_changes).and_return(['Created workflow'])

        result = transformer.transform
        expect(result[:color_flag]).to eq('create')
        expect(result[:action]).to eq('Translated text') # action_name for first_workflow
      end
    end

    context 'subflow scenario' do
      let(:subflow_entry) do
        base_entry.merge(
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(
              workflow_type: 5, # Workflow::TYPES[:subflow]
              module_type: 'ticket'
            )
          )
        )
      end

      it 'handles subflow type correctly' do
        transformer = described_class.new(subflow_entry)
        expect(transformer.instance_variable_get(:@flow_type)).to eq('subflow')
        expect(transformer.send(:object_type, subflow_entry[:content])).to eq('ticket_subflow')
      end
    end
  end
end
