# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/vendor_helper.rb'

describe AuditLog::Transformers::Vendor do
  let(:klass) { AuditLog::Transformers::Vendor }
  let(:module_name) { I18n.t('js_translations.audit_logs.transformer.object_type.itil_vendor') }

  describe '#Vendor create case' do
    it 'humanizes the create of a vendor' do
      hypertrail_response = mock_vendor_hypertail_response_create
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_create(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a vendor without description fields' do
      hypertrail_response = mock_vendor_hypertail_response_create
      hypertrail_response[:data][:content][:properties].delete(:description)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_create(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a vendor without address fields' do
      hypertrail_response = mock_vendor_hypertail_response_create
      hypertrail_response[:data][:content][:properties].delete(:address)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_create(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a vendor without user fields' do
      hypertrail_response = mock_vendor_hypertail_response_create
      TRANSFORM_SUPPORTED_FIELDS.each { |key| hypertrail_response[:data][:content][:properties].delete(key) }
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_create(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#Vendor update case' do
    it 'humanizes the update of a vendor' do
      hypertrail_response = mock_vendor_hypertail_response_update
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor without custom fields' do
      hypertrail_response = mock_vendor_hypertail_response_update
      hypertrail_response[:data][:content][:changes].delete(:custom_fields)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor without changes' do
      hypertrail_response = mock_vendor_hypertail_response_update
      hypertrail_response[:data][:content][:changes] = {}
      transformed = klass.new(hypertrail_response[:data], {}).transform
      expect(transformed).to be_nil
    end

    it 'humanizes the update of a vendor with name as single field update' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:name, ['Hp', 'HP update'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor with description as single field update' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:description, ['', 'this is a description'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor with address as single field update' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:description, ['old address', 'new address'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor with a custom field as single field update' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:custom_fields, { cf_atext: ['high variants', '']})
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor with a date custom field as single field update' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:custom_fields, { cf_assigned: [nil, '2024-12-17T00:00:00Z'] })
      allow_any_instance_of(AuditLog::Transformers::Vendor).to receive(:vendor_fields_name_to_label_hash).and_return({ 'cf_assigned' => { label: 'Assigned', field_type: :custom_date } })
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [['Modified Assigned from <strong>None</strong> to <strong>17 Dec, 2024</strong>']] # hard coded the expected value to avoid multiple stubs
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a single text field from value to None' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:mobile, ['923843122', nil])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a single text field from None to value' do
      hypertrail_response = mock_vendor_hypertrail_single_update_response(:phone, [nil, '12453'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a vendor with custom fields only update' do
      hypertrail_response = mock_vendor_hypertail_response_update
      hypertrail_response[:data][:content][:changes].keys.each { |key| hypertrail_response[:data][:content][:changes].delete(key) unless key == :custom_fields }
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_vendor_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#Vendor destroy case' do
    it 'humanizes the destroy of a vendor' do
      hypertrail_response = mock_vendor_hypertail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.description.deletion', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name])]]
      expect(transformed).to eq(expected_output)
    end
  end
end
