# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::ShiftTransformer do
  shared_examples "shift transformation" do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'case_inputs', 'shift', "#{action}_config.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'transformations', 'shift', "#{action}.json"))) }

  end

  describe "create shift toggle disabled" do
    it_behaves_like "shift transformation", 'create_end_date_toggle_disabled'
  end

  describe "create shift toggle enabled" do
    it_behaves_like "shift transformation", 'create_end_date_toggle_enabled'
  end

  describe "update shift toggle disabled" do
    it_behaves_like "shift transformation", 'update_end_date_toggle_disabled'
  end

  describe "create shift toggle enabled" do
    it_behaves_like "shift transformation", 'update_end_date_toggle_enabled'
  end

  describe "update shift" do
    it_behaves_like "shift transformation", 'update'
  end

  describe "delete shift" do
    it_behaves_like "shift transformation", 'delete'
  end

  describe "shift roster destroy" do
    it_behaves_like "shift transformation", 'shift_roster_destroy'
  end

  let(:entity) do
    {
      content: {
        properties: {
          name: 'Test Name',
          schedule_id: '123',
          schedule_name: 'Test Schedule',
          workspace_display_name: 'Test Workspace',
          rosters: [{ id: 107, roster_type: { id: 0} }],
          destroyed_rosters: [{ roster_type: nil }]
        },
        changes: {}
      },
      action: 'create',
      actor: { name: 'Test Actor' }
    }
  end

  subject { described_class.new(entity) }

  describe '#object_name' do
    it 'returns the correct object name' do
      expect(subject.object_name).to eq('Test Schedule')
    end
  end

  describe '#root_object_id' do
    it 'returns the correct root object id' do
      expect(subject.root_object_id).to eq('123')
    end
  end

  describe '#workspace_name' do
    it 'returns the correct workspace name' do
      expect(subject.workspace_name).to eq('Test Workspace')
    end
  end

  describe '#roster_action' do
    let(:roster_type_name) { 'daily' }
    let(:key) { 'DAILY' }
    context 'when roster_properties is nil' do
      it 'skips the next line' do
        humanized_changes = []
        subject.send(:roster_action, humanized_changes, { 'NonExistentRoster' => [] })
        expect(humanized_changes.length).to be(0)
      end
    end

    it 'finds the correct roster based on roster_type name' do
      allow(subject).to receive(:roster_action).and_call_original

      subject.send(:roster_action, [], [{}, {roster_type: { name: "xyz"}}])
      expect(subject).to have_received(:roster_action).with([], [{}, { roster_type: { name: "xyz" } }])
    end
  end

  context 'when roster_type is nil' do
    it 'does not add roster_destroy to humanized_changes' do
      humanized_changes = []
      subject.send(:generate_humanized_changes, 'create')
      expect(humanized_changes).not_to include(I18n.t("audit_log.oncall.description.shift.roster_destroy",  roster_type: 'nonexistentroster' ))
    end
  end
end
