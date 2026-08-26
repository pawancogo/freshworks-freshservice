# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::ScenarioAutomation do
  shared_examples :scenario_automation_transformer do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'scenario_automation', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'scenario_automation', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      scenario_automation_transformer = described_class.new(case_inputs["data"].deep_symbolize_keys!, {})
      actual_result = scenario_automation_transformer.transform[:changes]
      expect(actual_result).to match(expected_result)
    end
  end

  describe "create" do
    it_behaves_like :scenario_automation_transformer, 'create'
  end

  describe "update" do
    it_behaves_like :scenario_automation_transformer, 'update'
    it_behaves_like :scenario_automation_transformer, 'update_with_null_values'
    it_behaves_like :scenario_automation_transformer, 'update_watcher'
  end

  describe '#humanize_create' do
    let(:options) { {} }
    let(:transformer) { described_class.new(entry, options) }

    context 'when description is not present' do
      let(:entry) do
        {
          content: {
            type: 'ScenarioAutomation',
            properties: { description: '', name: 'test_name' },
            changes: {}
          },
          account_id: '1',
        }
      end

      it 'does not add description to humanized changes' do
        humanized_changes = []
        result = transformer.humanize_create(humanized_changes)
        expect(result).not_to include(["Add Description: "])
      end
    end

    context 'when action data is not present' do
      let(:entry) do
        {
          content: {
            type: 'ScenarioAutomation',
            properties: { description: 'Test description', name: 'test_name' },
            changes: {}
          },
          account_id: '1',
        }
      end

      it 'does not process action data change' do
        humanized_changes = []
        result = transformer.humanize_create(humanized_changes)
        expect(result).not_to include(["<strong>Modified Actions</strong>"])
      end
    end
  end

  describe '#get_label_for_field and #workspace_ticket_fields' do
    let(:options) { {} }
    let(:entry) do
      {
        content: {
          type: 'ScenarioAutomation',
          properties: { description: 'Test description', name: 'test_name', workspace_display_id: 'workspace_1' },
          changes: {}
        },
        account_id: '1',
      }
    end
    let(:transformer) { described_class.new(entry, options) }

    context 'when ticket field is not present' do
      it 'returns the field name' do
        allow(transformer).to receive(:get_ticket_field).with('field_name').and_return(nil)
        expect(transformer.get_label_for_field('field_name')).to eq('Deleted Field')
      end
    end

    context 'when workspace is not found' do
      it 'returns an empty array' do
        allow(::Workspace).to receive(:find_by).with(display_id: 'workspace_1').and_return(nil)
        expect(transformer.workspace_ticket_fields).to eq([])
      end
    end
  end

  describe '#get_label_for_field' do
    let(:options) { {} }
    let(:entry) do
      {
        content: {
          type: 'ScenarioAutomation',
          properties: { description: 'Test description', name: 'test_name', workspace_display_id: 'workspace_1' },
          changes: {}
        },
        account_id: '1',
      }
    end
    let(:transformer) { described_class.new(entry, options) }
    context 'when ticket field is archived' do
      it 'returns the archived field label' do
        ticket_field = double('TicketField', archived_field?: true, default?: false, translated_label: 'Archived Field')
        allow(transformer).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(transformer.get_label_for_field('field_name')).to eq(I18n.t('audit_log.jolt_common.label.archived_field'))
      end
    end
  end

end
