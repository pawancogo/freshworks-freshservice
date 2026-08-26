# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::CreateServiceRequestIntent, type: :unit do
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  let(:account) { @account }
  let(:user) { add_new_user(account).make_current }
  let(:service_item) { create_service_items_with_complex_fields(size: 1).first }
  let(:intent_meta) do
    {
      service_item_id: service_item.id,
      fields: [
        { name: 'employee_first_name', value: 'Shireesha' },
        { name: 'employee_last_name', value: 'K' },
        { name: 'custom_date_time', value: '2024-07-15T10:00:00Z' }
      ],
      status: 'POST_FORM_FILLING_CONFIRM'
    }
  end
  let(:params) { payload(options: { intent_meta: intent_meta, intent_type: 'create_service_request' }) }

  before do
    user
    allow_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).and_return(true)
  end

  describe '#call' do
    context 'when service request is successful' do
      it 'sends message to RTS' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call)
        described_class.new(params: params).call
      end
    end

    context 'when validation fails' do
      it 'delegates to SrPartialFormFillIntent' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(false)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent).to receive(:call)
        described_class.new(params: params).call
      end
    end

    context 'when order placement fails' do
      it 'delegates to SrPartialFormFillIntent' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(false)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent).to receive(:call)
        described_class.new(params: params).call
      end
    end
  end

  describe '#processed_fields' do
    let(:date_value) { '2024-07-15T10:00:00Z' }
    let(:fields) do
      [
        { name: 'employee_first_name', value: 'Shireesha' },
        { name: 'employee_last_name', value: 'K' },
        { name: 'custom_date_time', value: date_value }
      ]
    end
    let(:intent_meta) do
      {
        service_item_id: 123,
        fields: fields,
        status: 'POST_FORM_FILLING_CONFIRM'
      }
    end
    let(:params) { { responses: [{ intent_meta: intent_meta }] } }
    let(:item_fields) do
      {
        'employee_first_name' => double('Field', service_field_type: :custom_text),
        'employee_last_name' => double('Field', service_field_type: :custom_text),
        'custom_date_time' => double('Field', service_field_type: :custom_date_time)
      }
    end
    subject { described_class.new(params: params) }

    before do
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return(item_fields)
      allow(subject).to receive(:item_fields).and_return(item_fields)
    end

    it 'returns a hash with normal fields and splits custom_date_time fields' do
      result = subject.send(:processed_fields)
      expect(result[:employee_first_name]).to eq('Shireesha')
      expect(result[:employee_last_name]).to eq('K')
      expect(result[:custom_date_time_date]).to eq('2024-07-15')
      expect(result[:custom_date_time_time]).to eq('10:00 AM')
    end

    it 'skips fields not present in item_fields' do
      fields_with_extra = fields + [{ name: 'not_in_item', value: 'foo' }]
      intent_meta_with_extra = intent_meta.merge(fields: fields_with_extra)
      params_with_extra = { responses: [{ intent_meta: intent_meta_with_extra }] }
      subject_with_extra = described_class.new(params: params_with_extra)
      allow(subject_with_extra).to receive(:item_fields).and_return(item_fields)
      result = subject_with_extra.send(:processed_fields)
      expect(result).not_to have_key(:not_in_item)
    end

    it 'handles empty fields array' do
      intent_meta_empty = intent_meta.merge(fields: [])
      params_empty = { responses: [{ intent_meta: intent_meta_empty }] }
      subject_empty = described_class.new(params: params_empty)
      allow(subject_empty).to receive(:item_fields).and_return(item_fields)
      result = subject_empty.send(:processed_fields)
      expect(result).to eq({})
    end
  end
end
