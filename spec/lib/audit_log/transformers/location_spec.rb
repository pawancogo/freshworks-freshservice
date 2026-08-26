# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::Location do

  shared_examples :location do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'location', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'location', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      location = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = location.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  before do
    location_double1 = double(Cmdb::Location, name: 'India')
    location_double11 = double(Cmdb::Location, name: 'United States')
    allow(Account.current.cmdb_locations).to receive(:find_by).with(id: 1).and_return(location_double1)
    allow(Account.current.cmdb_locations).to receive(:find_by).with(id: nil).and_return(nil)
    allow(Account.current.cmdb_locations).to receive(:find_by).with(id: "11").and_return(location_double11)
  end

  describe "create" do
    it_behaves_like :location, 'location_create_with_all_attributes'
    it_behaves_like :location, 'location_create_with_name'
  end

  describe "update" do
    it_behaves_like :location, 'location_update_all_attributes'
    it_behaves_like :location, 'location_parent_update'
    it_behaves_like :location, 'location_parent_update_to_nil'
  end

  describe 'destroy' do
    it_behaves_like :location, 'location_destroy'
  end
end
