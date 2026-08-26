# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper
  setup :activate_authlogic

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe 'formula sync retry and FieldHandler behaviour' do
    let(:category) { create_service_category }

    it 'enqueues formula sync retry when ExpressionEvaluationService returns 429 rate limit' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      log_in(create_dummy_customer)
      new_service_item = create_service_item(category.id, name: 'Formula Rate Limit Item', cost: 50.0)
      formula_field_hash = get_field(type: :custom_text, formula: true, expression: "concat({{name}}, ' - Computed')", label: 'Formula Text')
      new_service_item.fields = (new_service_item.fields.as_json || []) + [formula_field_hash]
      new_service_item.save!
      new_service_item.reload
      allow(ExpressionEvaluationService).to receive(:call).with(
        action: :bulk_evaluate,
        params: anything
      ).and_return(
        {
          success: false,
          errors: [{ 'code' => 'rate_limit', 'message' => 'Rate limit exceeded' }],
          retry_after_seconds: 30
        }
      )
      allow(SidekiqWorker).to receive(:enqueue_at)
      post :service_request, params: {
        requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
        requested_item_values: { "#{new_service_item.display_id}": { item_id: "#{new_service_item.id}", requested_item_value_attributes: {} } },
        id: "#{new_service_item.display_id}"
      }, format: :json
      expect(response).to have_http_status(:success)
      expect(SidekiqWorker).to have_received(:enqueue_at).with(
        anything,
        Catalog::RequestedItemFormulaSyncWorker,
        hash_including(:requested_item_id, :account_id)
      )
    end

    it 'creates service request without error when FieldHandler.call returns nil' do
      allow(FormService::Formula::FieldHandler).to receive(:call).and_return(nil)
      allow(SidekiqWorker).to receive(:enqueue_at)
      log_in(create_dummy_customer)
      new_service_item = create_service_item(category.id)
      post :service_request, params: {
        requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
        requested_item_values: { "#{new_service_item.display_id}": { item_id: "#{new_service_item.id}", requested_item_value_attributes: {} } },
        id: "#{new_service_item.display_id}"
      }, format: :json
      expect(response).to have_http_status(:success)
      expect(SidekiqWorker).not_to have_received(:enqueue_at).with(
        anything,
        Catalog::RequestedItemFormulaSyncWorker,
        anything
      )
    end
  end

  describe '#handle_formula_fields' do
    let(:controller_instance) { described_class.new }
    let(:category) { create_service_category }
    let(:catalog_item) { create_service_item(category.id) }
    let(:formula_field_hash) { get_field(type: :custom_text) }

    before do
      formula_field_hash['field_options'] = { formula: 'true', expr: '#{name}' }
      catalog_item.fields = [formula_field_hash]
      catalog_item.save!

      allow(controller_instance).to receive(:current_account).and_return(Account.current)
      controller_instance.instance_variable_set(:@item, catalog_item)
    end

    it 'normalizes nil requested_item_value_attributes to {} and still runs combine_date_time and FieldHandler' do
      params_hash = ActionController::Parameters.new(
        requested_item_values: {
          '1' => {
            item_id: catalog_item.id.to_s,
            requested_item_value_attributes: nil
          }
        }
      )

      allow(controller_instance).to receive(:params).and_return(params_hash)
      allow(controller_instance).to receive(:combine_date_time_params_for_formula)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_return(double('Adapter'))
      allow(FormService::Formula::FieldHandler).to receive(:call)

      controller_instance.send(:handle_formula_fields)

      expect(params_hash[:requested_item_values]['1'][:requested_item_value_attributes]).to eq({})
      expect(controller_instance).to have_received(:combine_date_time_params_for_formula).with({})
      expect(FormService::Formula::FieldHandler).to have_received(:call).with(
        adapter: anything,
        attributes: {}
      )
    end
  end
end
