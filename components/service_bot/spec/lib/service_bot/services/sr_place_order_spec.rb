# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::SrPlaceOrder, type: :unit do
  describe '#ticket' do
    let(:service_request) { "Sample service request" }
    let(:item) { double('Item', id: 1, servicebot_fields: []) }
    let(:place_order) { ServiceBot::Services::SrPlaceOrder.new(item: item, payload: {}) }

    before do
      place_order.instance_variable_set(:@service_request, service_request)
    end

    it 'returns the service_request value' do
      expect(place_order.ticket).to eq(service_request)
    end
  end

  describe '#execute' do
    context 'when exception raised during order_placed' do
      it 'returns false and logs error' do
        validator_double = instance_double('ServiceBot::Validators::SrPlaceOrderValidation')
        allow(ServiceBot::Validators::SrPlaceOrderValidation).to receive(:new).and_return(validator_double)
        allow(validator_double).to receive(:construct_form_params).and_return({})
        sr_place_order = ServiceBot::Services::SrPlaceOrder.new(item: double('Item', display_id: 1), payload: {}, channel: :ms_teams, freddy_feedback: {})

        allow(sr_place_order).to receive(:order_placed).and_raise(RuntimeError)
        expect(Rails.logger).to receive(:error)
        expect(sr_place_order.execute).to eq(false)
      end
    end

    context 'when construct_form_params returns requested_item_values' do
      before do
        # Matches SrPlaceOrder#execute guard so merge_formula_field_values_into_params! runs
        allow(Account.current).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(Account.current).to receive(:support_v2?).and_return(true)
        allow(Account.current).to receive(:features_included?).and_wrap_original do |method, *args|
          (args.first == :formula_attachment_fields) ? true : method.call(*args)
        end
      end

      it 'calls FormService::Formula::FieldHandler before order_placed' do
        item = double('Catalog::Item', display_id: 99, id: 1, servicebot_fields: [])
        attributes = { 'cf_text_a' => 'operand' }
        form_params = {
          requested_item_values: {
            '99' => { requested_item_value_attributes: attributes }
          },
          requester_email: 'req@example.com',
          requested_for: 'req@example.com',
          id: 99
        }.with_indifferent_access

        validator_double = instance_double(ServiceBot::Validators::SrPlaceOrderValidation)
        allow(ServiceBot::Validators::SrPlaceOrderValidation).to receive(:new).and_return(validator_double)
        allow(validator_double).to receive(:construct_form_params).and_return(form_params)

        adapter_double = instance_double(FormService::Formula::Adapters::CatalogItemAdapter)
        allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).with(item).and_return(adapter_double)

        expected_attrs = attributes.stringify_keys.with_indifferent_access
        expect(FormService::Formula::FieldHandler).to receive(:call).with(adapter: adapter_double, attributes: expected_attrs)

        sr = ServiceBot::Services::SrPlaceOrder.new(item: item, payload: {}, channel: :ms_teams, freddy_feedback: {})
        allow(sr).to receive(:order_placed).and_return(true)
        expect(sr).to receive(:combine_date_time_params_for_formula).and_call_original

        sr.execute
      end

      it 'sets retry_formula_sync_after_commit on requested_item_values when FieldHandler is rate-limited' do
        item = double('Catalog::Item', display_id: 99, id: 1, servicebot_fields: [])
        attributes = { 'cf_text_a' => 'x' }
        form_params = {
          requested_item_values: {
            '99' => { requested_item_value_attributes: attributes }
          },
          requester_email: 'req@example.com',
          requested_for: 'req@example.com',
          id: 99
        }.with_indifferent_access

        validator_double = instance_double(ServiceBot::Validators::SrPlaceOrderValidation)
        allow(ServiceBot::Validators::SrPlaceOrderValidation).to receive(:new).and_return(validator_double)
        allow(validator_double).to receive(:construct_form_params).and_return(form_params)

        adapter_double = instance_double(FormService::Formula::Adapters::CatalogItemAdapter)
        allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).with(item).and_return(adapter_double)

        handler_double = instance_double(FormService::Formula::FieldHandler)
        allow(handler_double).to receive(:retry_formula_sync_after_commit?).and_return(true)
        allow(handler_double).to receive(:retry_after_seconds).and_return(30)
        allow(FormService::Formula::FieldHandler).to receive(:call).and_return(handler_double)

        sr = ServiceBot::Services::SrPlaceOrder.new(item: item, payload: {}, channel: :ms_teams, freddy_feedback: {})
        allow(sr).to receive(:order_placed).and_return(true)

        sr.execute

        bucket = form_params[:requested_item_values]['99']
        expect(bucket[:retry_formula_sync_after_commit]).to eq(true)
        expect(bucket[:formula_sync_retry_after_seconds]).to eq(30)
      end
    end
  end

  describe '#merge_formula_field_values_into_params! early exits' do
    let(:item) { double('Catalog::Item', display_id: 99, id: 1, servicebot_fields: []) }
    let(:validator_double) { instance_double(ServiceBot::Validators::SrPlaceOrderValidation) }

    let(:place_order) do
      allow(ServiceBot::Validators::SrPlaceOrderValidation).to receive(:new).and_return(validator_double)
      allow(validator_double).to receive(:construct_form_params).and_return({})
      ServiceBot::Services::SrPlaceOrder.new(item: item, payload: {}, channel: :ms_teams, freddy_feedback: {})
    end

    it 'returns when @params is blank without calling FieldHandler' do
      place_order.instance_variable_set(:@params, {})
      expect(FormService::Formula::FieldHandler).not_to receive(:call)
      place_order.send(:merge_formula_field_values_into_params!)
    end

    it 'returns when requested_item_values is blank without calling FieldHandler' do
      place_order.instance_variable_set(:@params, { requester_email: 'a@b.com' }.with_indifferent_access)
      expect(FormService::Formula::FieldHandler).not_to receive(:call)
      place_order.send(:merge_formula_field_values_into_params!)
    end

    it 'returns when item bucket for display_id is blank without calling FieldHandler' do
      place_order.instance_variable_set(
        :@params,
        { requested_item_values: { '1' => { requested_item_value_attributes: { 'cf_x' => '1' } } } }.with_indifferent_access
      )
      expect(FormService::Formula::FieldHandler).not_to receive(:call)
      place_order.send(:merge_formula_field_values_into_params!)
    end

    it 'returns when requested_item_value_attributes is not a Hash without calling FieldHandler' do
      place_order.instance_variable_set(
        :@params,
        { requested_item_values: { '99' => { requested_item_value_attributes: [] } } }.with_indifferent_access
      )
      expect(FormService::Formula::FieldHandler).not_to receive(:call)
      place_order.send(:merge_formula_field_values_into_params!)
    end
  end

  describe '#apply_formula_sync_retry_flags_to_item_bucket' do
    let(:item) { double('Catalog::Item', display_id: 1, id: 1, servicebot_fields: []) }
    let(:validator_double) { instance_double(ServiceBot::Validators::SrPlaceOrderValidation) }

    let(:place_order) do
      allow(ServiceBot::Validators::SrPlaceOrderValidation).to receive(:new).and_return(validator_double)
      allow(validator_double).to receive(:construct_form_params).and_return({})
      ServiceBot::Services::SrPlaceOrder.new(item: item, payload: {}, channel: :ms_teams, freddy_feedback: {})
    end

    it 'returns without setting retry keys when handler is blank' do
      bucket = {}
      place_order.send(:apply_formula_sync_retry_flags_to_item_bucket, bucket, nil)
      expect(bucket).to eq({})
    end

    it 'returns without setting retry keys when handler does not request retry after commit' do
      bucket = {}
      handler = instance_double(FormService::Formula::FieldHandler, retry_formula_sync_after_commit?: false)
      place_order.send(:apply_formula_sync_retry_flags_to_item_bucket, bucket, handler)
      expect(bucket).not_to have_key(:retry_formula_sync_after_commit)
      expect(bucket).not_to have_key(:formula_sync_retry_after_seconds)
    end
  end
end
