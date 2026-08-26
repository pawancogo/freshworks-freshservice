# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::ScheduleTransformer do
  shared_examples "schedule transformation" do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'case_inputs', 'schedule', "#{action}_config.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'transformations', 'schedule', "#{action}.json"))) }

    it "should match the transformation" do
      transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      result = transformer.transform_description
      expect(result).to eq(expected_result)
    end
  end

  describe "create schedule" do
    it_behaves_like "schedule transformation", 'create'
  end

  describe "update schedule" do
    it_behaves_like "schedule transformation", 'update'
  end

  describe "delete schedule" do
    it_behaves_like "schedule transformation", 'delete'
  end

  let(:entity) do
    {
      content: {
        properties: {
          name: 'Test Name',
          id: '123',
          workspace_display_name: 'Test Workspace'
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
      expect(subject.object_name).to eq('Test Name')
    end
  end

  describe '#get_action' do
    it 'returns the correct action' do
      expect(subject.get_action).to eq('create')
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
end
