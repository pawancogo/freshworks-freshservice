# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::Account do
  let(:klass) { AuditLog::Transformers::Account }

  describe '#Account create' do
    it "humanize_create" do
      input_file_path = Rails.root.join('spec/audit_log/account/inputs/hypertrail_response_of_type_create.json')
      output_file_path = Rails.root.join('spec/audit_log/account/outputs/expected_output_for_create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#Account update' do
    it "humanize_update" do
      input_file_path = Rails.root.join('spec/audit_log/account/inputs/hypertrail_response_of_type_update.json')
      output_file_path = Rails.root.join('spec/audit_log/account/outputs/expected_output_for_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end
end
