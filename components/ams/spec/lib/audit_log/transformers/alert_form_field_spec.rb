# frozen_string_literal: true

require_relative '../../../spec_helper'

describe AuditLog::Transformers::AlertFormField do
  include Ams::AuditLogsHelper

  describe '#AlertCustomField create case' do
    it 'humanizes the create of a alert custom field' do
      hypertrail_response = mock_alert_form_field_hypertail_response_create
      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.creation",  module_name: 'Alert Custom Field', name: 'test_single_line_31' )]
      expect(transformed).to eq(expected_output)
    end

    context 'with persist field' do
      it 'shows auto-update enabled message when persist is false' do
        hypertrail_response = mock_alert_form_field_hypertail_response_create(false)
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.creation", module_name: 'Alert Custom Field', name: 'test_single_line_31')]
        expected_output << ['Auto update based on similar incoming alerts was enabled']
        expect(transformed).to eq(expected_output)
      end

      it 'shows auto-update not enabled message when persist is true' do
        hypertrail_response = mock_alert_form_field_hypertail_response_create(true)
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.creation", module_name: 'Alert Custom Field', name: 'test_single_line_31')]
        expected_output << ['Auto update based on similar incoming alerts was not enabled']
        expect(transformed).to eq(expected_output)
      end

      it 'does not show auto-update message when persist is nil' do
        hypertrail_response = mock_alert_form_field_hypertail_response_create(nil)
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.creation", module_name: 'Alert Custom Field', name: 'test_single_line_31')]
        expect(transformed).to eq(expected_output)
      end

      it 'does not show auto-update message when field_options is nil' do
        hypertrail_response = mock_alert_form_field_hypertail_response_create(false)
        # Set field_options to nil to cover line 16
        hypertrail_response[:data][:content][:properties][:field_options] = nil
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.creation", module_name: 'Alert Custom Field', name: 'test_single_line_31')]
        expect(transformed).to eq(expected_output)
      end

      it 'does not show auto-update message when field_options is not a Hash' do
        hypertrail_response = mock_alert_form_field_hypertail_response_create(false)
        # Set field_options to a string to cover line 16 condition
        hypertrail_response[:data][:content][:properties][:field_options] = "not_a_hash"
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.creation", module_name: 'Alert Custom Field', name: 'test_single_line_31')]
        expect(transformed).to eq(expected_output)
      end
    end
  end

  describe '#AlertCustomField update case' do
    it 'humanizes the update of a alert custom field' do
      hypertrail_response = mock_alert_form_field_hypertail_response_update({ label: ['test single line 31', 'test single line 32'] })
      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.updation",  module_name: "Alert Custom Field", name: "test single line 32" )]
      expected_output << [I18n.t("audit_log.jolt_common.description.update",  field: "Field Name", previous_val: "test single line 31", new_val: "test single line 32" )]
      expect(transformed).to eq(expected_output)
    end

    context 'with persist field changes' do
      it 'shows auto-update enabled message when persist changes from true to false' do
        hypertrail_response = mock_alert_form_field_hypertail_response_update({ persist: [true, false] })
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.updation", module_name: "Alert Custom Field", name: "test single line 32")]
        expected_output << ['Auto update based on similar incoming alerts was enabled']
        expect(transformed).to eq(expected_output)
      end

      it 'shows auto-update turned off message when persist changes from false to true' do
        hypertrail_response = mock_alert_form_field_hypertail_response_update({ persist: [false, true] })
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.updation", module_name: "Alert Custom Field", name: "test single line 32")]
        expected_output << ['Auto update based on similar incoming alerts was turned off']
        expect(transformed).to eq(expected_output)
      end

      it 'handles both persist and other field changes together' do
        hypertrail_response = mock_alert_form_field_hypertail_response_update({ label: ['test single line 31', 'test single line 32'], persist: [false, true] })
        transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
        expected_output = []
        expected_output << [I18n.t("audit_log.jolt_common.description.updation", module_name: "Alert Custom Field", name: "test single line 32")]
        expected_output << [I18n.t("audit_log.jolt_common.description.update", field: "Field Name", previous_val: "test single line 31", new_val: "test single line 32")]
        expected_output << ['Auto update based on similar incoming alerts was turned off']
        expect(transformed).to eq(expected_output)
      end
    end
  end

  describe '#AlertCustomField destroy case' do
    it 'humanizes the destroy of a alert custom field' do
      hypertrail_response = mock_alert_form_field_hypertail_response_destroy
      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = []
      expected_output << [I18n.t("audit_log.jolt_common.description.deletion",  module_name: "Alert Custom Field", name: "test single line 32" )]
      expect(transformed).to eq(expected_output)
    end
  end
end
