# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/department_field_helper.rb'

describe AuditLog::Transformers::DepartmentField do
  let(:klass) { AuditLog::Transformers::DepartmentField }

  describe '#DepartmentField create case' do
    it 'humanizes the create of a department field' do
      hypertrail_response = mock_department_field_hypertail_response_create
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: 'Department Field', name: 'untitled' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: '', attribute_val: AuditLog::Transformers::TransformerConstants::DEPARTMENT_FIELD_REQUIRED_STR )]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a department field with custom field not required' do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
      hypertrail_response = mock_department_field_hypertail_response_create_custom_field_not_required
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: 'Company Field', name: 'untitled' )]
      expected_output << [I18n.t("audit_log.jolt_common.description.set_attribute",  attribute_name: '', attribute_val: AuditLog::Transformers::TransformerConstants::DEPARTMENT_FIELD_NOT_REQUIRED_STR )]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a department field with required nil' do
      hypertrail_response = mock_department_field_hypertail_response_create_required_val_nil
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: 'Department Field', name: 'untitled' )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#DepartmentField update case' do
    it 'humanizes the update of a department field' do
      hypertrail_response = mock_department_field_hypertail_response_update
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Department Field", name: "test single line 32" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Label", previous_val: "test single line 31", new_val: "test single line 32" )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#DepartmentField destroy case' do
    it 'humanizes the destroy of a department field' do
      hypertrail_response = mock_department_field_hypertail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.deletion",  module_name: "Department Field", name: "test single line 32" )]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#DepartmentField delete case' do
    it 'humanizes the destroy of a department field' do
      hypertrail_response = mock_department_field_hypertail_response_delete
      transformed = klass.new(hypertrail_response[:data], {}).transform
      expected_output = nil
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#handle_label_attribute' do
    let(:hypertrail_response) { mock_department_field_hypertail_response_delete }
    let(:klass_instance) { klass.new(hypertrail_response[:data], {}) }

    context 'when translation key exists' do
      before do
        allow(I18n).to receive(:exists?).and_return(true)
        allow(I18n).to receive(:t).and_return('translated label')
      end

      it 'returns the translated label' do
        expect(klass_instance.send(:handle_label_attribute)).to eq('translated label')
      end
    end

    context 'when translation key does not exist' do
      before do
        allow(I18n).to receive(:exists?).and_return(false)
      end

      it 'returns "Label"' do
        expect(klass_instance.send(:handle_label_attribute)).to eq('Label')
      end
    end
  end
end
