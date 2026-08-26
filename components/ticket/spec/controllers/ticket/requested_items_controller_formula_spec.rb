# frozen_string_literal: true
# Focused spec for formula sync and FieldHandler edge cases to avoid slow spec issues
# when running the full requested_items_controller_spec.
require 'spec_helper'
require_relative '../../spec_helper'

module Ticket
  RSpec.describe RequestedItemsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::RequestedItemsTestHelper)
    include ::Catalog::ItemHelper

    def wrap_cname(params = {})
      { requested_item: params }
    end

    context 'create with formula / FieldHandler edge cases' do
      before do
        setup
        @category = create_service_category
        @item = create_service_item(@category.id)
        @ticket_id = create_service_request(item_id: @item.id)
        stub_public_api
      end

      it 'enqueues formula sync retry when ExpressionEvaluationService returns 429 rate limit' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        category = create_service_category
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
        params = { item_id: new_service_item.id }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
        expect(SidekiqWorker).to have_received(:enqueue_at).with(
          anything,
          Catalog::RequestedItemFormulaSyncWorker,
          hash_including(:requested_item_id, :account_id)
        )
      end

      it 'creates requested item without error when FieldHandler.call returns nil' do
        stub_private_api
        allow(FormService::Formula::FieldHandler).to receive(:call).and_return(nil)
        allow(SidekiqWorker).to receive(:enqueue_at)
        category = create_service_category
        new_service_item = create_service_item(category.id)
        params = { item_id: new_service_item.id }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
        expect(SidekiqWorker).not_to have_received(:enqueue_at).with(
          anything,
          Catalog::RequestedItemFormulaSyncWorker,
          anything
        )
      end
    end
  end
end
