# frozen_string_literal: true
require 'json'
require 'spec_helper'
load 'support/audit_log/department_helper.rb'
load 'support/audit_log/user_helper.rb'

describe AuditLog::Transformers::Department do
  let(:klass) { AuditLog::Transformers::Department }
  let(:dummy_requester) { get_dummy_requester }

  describe '#Department create case' do
    it "humanize_create" do
      hypertrail_response = mock_department_hypertail_response_create
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: "Department", name: "Test department" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Description", attribute_val: '' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Domains", attribute_val: 'abc.com' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Department Head", attribute_val: "head 1" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Prime User", attribute_val: "prime 1" )]
      expect(transformed).to eq(expected_output)
    end

    it "module name not in hash" do
      hypertrail_response = mock_department_hypertail_response_create_no_module_in_hash
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: "itil_department1", name: "Test department" )]
      expect(transformed).to eq(expected_output)
    end

    it "custom fields" do
      file_path = Rails.root.join('spec/audit_log/department/inputs/hypertail_response_of_type_create_with_custom_fields.json')
      hypertrail_response = read_json_file(file_path)
      department_fields_name_to_label_hash = { 'cf_str01' => 'Custom Field 1', 'cf_str02' => 'Custom Field 2', 'cf_date01' => 'Custom Field 3' }
      class_obj = klass.new(hypertrail_response[:data], {})
      class_obj.instance_variable_set(:@department_field_name_to_label_hash, department_fields_name_to_label_hash)
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: "itil_department1", name: "Test department" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Custom Field 1", attribute_val: 'single line text' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Custom Field 2", attribute_val: 'multi line text' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: "Custom Field 3", attribute_val: '2024-08-07' )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#humanize_update' do
    it 'humanizes the update of a company' do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
      hypertrail_response = mock_department_hypertail_response_update(dummy_requester)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Company", name: "Test department" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Domains", previous_val: AuditLog::Transformers::TransformerConstants::NONE, new_val: 'abc.com' )]
      forgotten_user = I18n.t("audit_log.jolt_common.description.forgotten_user")
      requester_info = dummy_requester.values.first
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Company Head", previous_val: forgotten_user, new_val: requester_info.name )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Prime User", previous_val: AuditLog::Transformers::TransformerConstants::NONE, new_val: forgotten_user )]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a department' do
      hypertrail_response = mock_department_hypertail_response_update(dummy_requester)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Department", name: "Test department" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Domains", previous_val: AuditLog::Transformers::TransformerConstants::NONE, new_val: 'abc.com' )]
      forgotten_user = I18n.t("audit_log.jolt_common.description.forgotten_user")
      requester_info = dummy_requester.values.first
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Department Head", previous_val: forgotten_user, new_val: requester_info.name )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Prime User", previous_val: AuditLog::Transformers::TransformerConstants::NONE, new_val: forgotten_user )]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a department without head and prime changes' do
      hypertrail_response = mock_department_hypertail_response_update_without_head_prime
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Department", name: "Test department" )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update_large_fields',  field: 'Description' )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update',  field: 'Domains', previous_val: 'abc.com', new_val: AuditLog::Transformers::TransformerConstants::NONE )]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a department with custom fields' do
      file_path = Rails.root.join('spec/audit_log/department/inputs/hypertail_response_of_type_update_with_custom_fields.json')
      hypertrail_response = read_json_file(file_path)
      department_fields_name_to_label_hash = { 'cf_str01' => 'Custom Field 1', 'cf_str02' => 'Custom Field 2', 'cf_str03' => 'Custom Field 3' }
      class_obj = klass.new(hypertrail_response[:data], {})
      class_obj.instance_variable_set(:@department_field_name_to_label_hash, department_fields_name_to_label_hash)
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Department", name: "Test department" )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update_large_fields',  field: 'Description' )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update',  field: 'Domains', previous_val: 'abc.com', new_val: AuditLog::Transformers::TransformerConstants::NONE )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update',  field: 'Custom Field 1', previous_val: 'single line text 1', new_val: 'single line text 2' )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update',  field: 'Custom Field 2', previous_val: AuditLog::Transformers::TransformerConstants::NONE, new_val: 'multi line text' )]
      expected_output << [I18n.t('audit_log.jolt_common.description.update',  field: 'Custom Field 3', previous_val: 'test line' , new_val: AuditLog::Transformers::TransformerConstants::NONE )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#humanize_destroy' do
    it 'humanizes the destroy of a department' do
      hypertrail_response = mock_department_hypertail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.deletion",  module_name: "Department", name: "Test department 52" )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe 'process_custom_fields' do
    it 'handles unknown action' do
      file_path = Rails.root.join('spec/audit_log/department/inputs/hypertail_response_of_type_create_with_custom_fields.json')
      hypertrail_response = read_json_file(file_path)
      action = :unknown_action
      humanized_changes = []
      state_change = [{ name: 'cf_str01', value: [ nil, 'single line text' ] }]
      klass.new(hypertrail_response[:data], {}).send(:process_custom_fields, humanized_changes, state_change, action)
      expected_humanized_changes = []
      expect(humanized_changes).to eq(expected_humanized_changes)
    end
  end
end
