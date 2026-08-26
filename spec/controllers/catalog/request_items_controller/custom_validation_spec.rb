# frozen_string_literal: true
require 'spec_helper'

describe Catalog::RequestItemsController, 'custom_validation', type: :controller do
  include TicketHelper
  include RolesHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include APIAuthHelper
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @category = create_service_category
  end

  before(:each) do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    login_admin
  end

  describe '#show - @validation_expression_placeholders' do
    context 'when service_catalog_custom_validation? is true' do
      it 'sets @validation_expression_placeholders from the item' do
        item = double('item', id: 1)
        placeholders_array = [
          { name: 'cf_field_1', field_options: { validation_expr: { placeholders: %w[other current_field] } } }
        ]

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)

        controller.instance_variable_set(:@item, item)
        allow(item).to receive(:validation_expression_placeholders).with(strip: false).and_return(placeholders_array)
        allow(controller).to receive(:init_service_request_business_rules)
        allow(controller).to receive(:respond_to)

        controller.send(:show)

        expect(controller.instance_variable_get(:@validation_expression_placeholders)).to eq(placeholders_array)
      end
    end

    context 'when service_catalog_custom_validation? is false' do
      it 'does not set @validation_expression_placeholders' do
        item = double('item', id: 1)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)

        controller.instance_variable_set(:@item, item)
        allow(controller).to receive(:init_service_request_business_rules)
        allow(controller).to receive(:respond_to)

        controller.send(:show)

        expect(controller.instance_variable_get(:@validation_expression_placeholders)).to be_nil
      end
    end
  end

  describe '#validate_custom_fields' do
    context 'when internal_api_call is not "true"' do
      it 'returns early and does not run custom validation' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        controller.params[:internal_api_call] = 'false'
        controller.params[:requested_item_values] = { '1' => { requested_item_value_attributes: { 'cf_1' => 'x' } } }

        expect(controller).not_to receive(:collect_custom_field_validation_errors)
        controller.send(:validate_custom_fields)
      end
    end

    context 'when service_catalog_custom_validation? is false' do
      it 'returns early and does not run custom validation' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = { '1' => { requested_item_value_attributes: { 'cf_1' => 'x' } } }

        expect(controller).not_to receive(:collect_custom_field_validation_errors)
        controller.send(:validate_custom_fields)
      end
    end

    context 'when requested_item_values is blank' do
      it 'returns early without rendering' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {}

        expect { controller.send(:validate_custom_fields) }.not_to raise_error
        expect(controller.response_body).to be_blank
      end
    end

    context 'when requested_item_values is nil' do
      it 'returns early without rendering' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = nil

        expect { controller.send(:validate_custom_fields) }.not_to raise_error
      end
    end

    context 'when item is not found for a requested_item_values key' do
      it 'skips that entry and does not add validation errors or render' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(nil)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          '999999' => { item_id: '1', requested_item_value_attributes: { 'cf_1' => 'x' } }
        }

        expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to receive(:call)
        controller.send(:validate_custom_fields)
        expect(controller.response_body).to be_blank
      end
    end

    context 'when requested_item_value_attributes (custom_fields) is blank for an item' do
      it 'skips validation for that item and does not render' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: 123).and_return(item)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          '123' => { item_id: item.id.to_s, requested_item_value_attributes: {} }
        }

        expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to receive(:call)
        controller.send(:validate_custom_fields)
        expect(controller.response_body).to be_blank
      end
    end

    context 'when requested_item_value_attributes is nil for an item' do
      it 'skips validation for that item and does not render' do
        item = create_service_item(@category.id)
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: 456).and_return(item)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          '456' => { item_id: item.id.to_s, requested_item_value_attributes: nil }
        }

        expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to receive(:call)
        controller.send(:validate_custom_fields)
      end
    end

    context 'when custom validation passes (no error fields)' do
      it 'does not render' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: item.display_id.to_i).and_return(item)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          item.display_id.to_s => { requested_item_value_attributes: { 'cf_1' => 'value' } }
        }

        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([])

        controller.send(:validate_custom_fields)
        expect(controller.response_body).to be_blank
      end
    end

    context 'when custom validation fails (error_fields present)' do
      it 'renders json with status false, error_code 400, errors string and custom_validation_errors array' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        field_double = double('field', name: 'cf_custom_field', field_options: { 'validation_error_message' => 'Must be longer than 10 characters' })
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: item.display_id.to_i).and_return(item)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          item.display_id.to_s => { requested_item_value_attributes: { 'cf_1' => 'short' } }
        }

        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([field_double])

        expect(controller).to receive(:render) do |options|
          expect(options[:status]).to eq(:unprocessable_entity)
          json = options[:json]
          expect(json[:status]).to eq(false)
          expect(json[:error_code]).to eq(400)
          expect(json[:errors]).to be_present
          expect(json[:errors]).to include('cf_custom_field')
          expect(json[:errors]).to include('Must be longer than 10 characters')
          expect(json[:custom_validation_errors]).to be_an(Array)
          expect(json[:custom_validation_errors].size).to eq(1)
          expect(json[:custom_validation_errors].first).to include(
            field: 'cf_custom_field',
            message: 'Must be longer than 10 characters',
            meta: { type: 'inline' }
          )
        end

        controller.send(:validate_custom_fields)
      end
    end

    context 'when multiple fields fail validation' do
      it 'renders combined error message and all entries in custom_validation_errors' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        f1 = double('field1', name: 'cf_field_one', field_options: { 'validation_error_message' => 'Error one' })
        f2 = double('field2', name: 'cf_field_two', field_options: { 'validation_error_message' => 'Error two' })
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: item.display_id.to_i).and_return(item)
        controller.params[:internal_api_call] = 'true'
        controller.params[:requested_item_values] = {
          item.display_id.to_s => { requested_item_value_attributes: { 'cf_1' => 'x', 'cf_2' => 'y' } }
        }

        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([f1, f2])

        expect(controller).to receive(:render) do |options|
          expect(options[:status]).to eq(:unprocessable_entity)
          json = options[:json]
          expect(json[:status]).to eq(false)
          expect(json[:custom_validation_errors].size).to eq(2)
          expect(json[:errors]).to include('Error one')
          expect(json[:errors]).to include('Error two')
          json[:custom_validation_errors].each do |err|
            expect(err[:meta]).to eq(type: 'inline')
          end
        end

        controller.send(:validate_custom_fields)
      end
    end

    describe '#collect_custom_field_validation_errors' do
      it 'returns validation errors with field, message, and meta for each error field' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        field_double = double('field', name: 'cf_my_field', field_options: { 'validation_error_message' => 'Value too short' })
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: item.display_id.to_i).and_return(item)
        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([field_double])

        requested_item_values = {
          item.display_id.to_s => { requested_item_value_attributes: { 'cf_1' => 'x' } }
        }
        result = controller.send(:collect_custom_field_validation_errors, requested_item_values)

        expect(result).to eq([
          { field: 'cf_my_field', message: 'Value too short', meta: { type: 'inline' } }
        ])
      end

      it 'returns empty array when ValidationEvaluator returns no error fields' do
        item = create_service_item(@category.id)
        item.update_column(:display_id, item.id) if item.display_id.blank?
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(display_id: item.display_id.to_i).and_return(item)
        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([])

        requested_item_values = {
          item.display_id.to_s => { requested_item_value_attributes: { 'cf_1' => 'valid' } }
        }
        result = controller.send(:collect_custom_field_validation_errors, requested_item_values)

        expect(result).to eq([])
      end

      it 'skips entries when item is not found' do
        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(nil)
        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call)

        requested_item_values = { '999999' => { requested_item_value_attributes: { 'cf_1' => 'x' } } }
        result = controller.send(:collect_custom_field_validation_errors, requested_item_values)

        expect(result).to eq([])
        expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to have_received(:call)
      end
    end

    describe '#process_custom_validation_for_item' do
      it 'calls ValidationEvaluator with CatalogItemAdapter and custom_fields attributes' do
        item = create_service_item(@category.id)
        custom_attrs = { 'cf_custom_1' => 'value' }

        expect(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).with(
          adapter: kind_of(FormService::Formula::Adapters::CatalogItemAdapter),
          attributes: custom_attrs
        ).and_return([])

        controller.send(:process_custom_validation_for_item, item, custom_attrs)
      end

      it 'returns whatever ValidationEvaluator.call returns' do
        item = create_service_item(@category.id)
        custom_attrs = { 'cf_1' => 'x' }
        error_fields = [double('field', label: 'F', field_options: {})]

        allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return(error_fields)

        result = controller.send(:process_custom_validation_for_item, item, custom_attrs)
        expect(result).to eq(error_fields)
      end
    end
  end
end
