# frozen_string_literal: true
# Extracted from request_items_controller_spec.rb to avoid slow spec (formula sync retry / FieldHandler nil).
require_relative '../../spec_helper'

module Ticket
  RSpec.describe RequestItemsController, 'formula sync', type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Catalog::ItemHelper)
    include(::Catalog::ApiItemsTestHelper)

    before { setup }

    before_all do
      @category = create_service_category
      @permanent_item = create_service_item(@category.id, item_type: 1, attachment_visibility: true)
    end

    def wrap_cname(params)
      { request_item: params }
    end

    it 'enqueues formula sync retry when ExpressionEvaluationService returns 429 rate limit' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      item = create_service_item(@category.id, name: 'Formula Rate Limit Item', cost: 50.0)
      formula_field_hash = get_field(type: :custom_text, formula: true, expression: "concat({{name}}, ' - Computed')", label: 'Formula Text')
      item.fields = (item.fields.as_json || []) + [formula_field_hash]
      item.save!
      item.reload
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
      user = User.first
      post(:create, construct_params(item_id: item.display_id, quantity: 1, email: user.email, requested_for: user.email))
      assert_response(200)
      expect(SidekiqWorker).to have_received(:enqueue_at).with(
        anything,
        Catalog::RequestedItemFormulaSyncWorker,
        hash_including(:requested_item_id, :account_id)
      )
    end

    it 'creates service request without error when FieldHandler.call returns nil' do
      allow(FormService::Formula::FieldHandler).to receive(:call).and_return(nil)
      allow(SidekiqWorker).to receive(:enqueue_at)
      user = User.first
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']).to be_truthy
      expect(SidekiqWorker).not_to have_received(:enqueue_at).with(
        anything,
        Catalog::RequestedItemFormulaSyncWorker,
        anything
      )
    end
  end
end
