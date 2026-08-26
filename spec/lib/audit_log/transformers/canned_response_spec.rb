# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::CannedResponse do

  shared_examples :canned_response do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'canned_response', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'canned_response', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      canned_response = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = canned_response.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  before do
    stub_const('AuditLog::Transformers::CannedResponse::RESPONSE_ATTRIBUTES', %i[title content_html folder_id access_type invalid_key].freeze)
    folder_double3 = double(Admin::CannedResponses::Folder, display_name: 'test folder')
    folder_double1 = double(Admin::CannedResponses::Folder, display_name: 'general folder')
    allow(Account.current.canned_response_folders).to receive(:find_by).with(id: 3).and_return(folder_double3)
    allow(Account.current.canned_response_folders).to receive(:find_by).with(id: 1).and_return(folder_double1)
  end

  describe "create" do
    it_behaves_like :canned_response, 'canned_response_create_with_all_agents'
    it_behaves_like :canned_response, 'canned_response_create_with_group_agent'
    it_behaves_like :canned_response, 'canned_response_create_with_myself'
  end

  describe "update" do
    it_behaves_like :canned_response, 'canned_response_update'
    it_behaves_like :canned_response, 'canned_response_single_update'
    it_behaves_like :canned_response, 'canned_response_update_visible_to_myself'
  end

  describe 'destroy' do
    it_behaves_like :canned_response, 'canned_response_destroy'
    it_behaves_like :canned_response, 'canned_response_destroy_visible_to_myself'
  end
end
