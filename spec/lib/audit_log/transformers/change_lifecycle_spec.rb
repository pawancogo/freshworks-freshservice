# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::ChangeLifecycle do
  let(:klass) { AuditLog::Transformers::ChangeLifecycle }

  describe '# Change Lifecycle update' do
    it "update: toggled status to inactive" do
      input_file_path = Rails.root.join('spec/audit_log/change_lifecycle/input/update_1.json')
      output_file_path = Rails.root.join('spec/audit_log/change_lifecycle/output/update_1.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "update: toggled status to active" do
      input_file_path = Rails.root.join('spec/audit_log/change_lifecycle/input/update_2.json')
      output_file_path = Rails.root.join('spec/audit_log/change_lifecycle/output/update_2.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "update: updated States and state transitions" do
      input_file_path = Rails.root.join('spec/audit_log/change_lifecycle/input/update_3.json')
      output_file_path = Rails.root.join('spec/audit_log/change_lifecycle/output/update_3.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "update: reordered states" do
      input_file_path = Rails.root.join('spec/audit_log/change_lifecycle/input/update_4.json')
      output_file_path = Rails.root.join('spec/audit_log/change_lifecycle/output/update_4.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end
end
