# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::EpTransformer, type: :service do
  shared_examples "ep transformation" do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'case_inputs', 'ep', "#{action}_config.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('components', 'ocs', 'spec', 'lib', 'ocs', 'audit_logs', 'transformations', 'ep', "#{action}.json"))) }

    it "should match the transformation" do
      transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      result = transformer.transform_description
      result.each do |res|
        puts "result: #{res}"
      end
      expected_result.each do |eres|
        puts "expected_result: #{eres}"
      end
      expect(result).to eq(expected_result)
    end
  end

  describe "create escalation policy" do
    it_behaves_like "ep transformation", 'create'
  end

  describe "create escalation policy" do
    it_behaves_like "ep transformation", 'create_2'
  end

  describe "update escalation policy" do
    it_behaves_like "ep transformation", 'update'
  end

  describe "update escalation policy" do
    it_behaves_like "ep transformation", 'update_2'
  end

  describe "delete  escalation policy" do
    it_behaves_like "ep transformation", 'delete'
  end

  let(:entity) do
    {
      content: {
        properties: {
          name: 'Test Name',
          schedule_id: '123',
          schedule_name: 'Test Schedule',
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
end
