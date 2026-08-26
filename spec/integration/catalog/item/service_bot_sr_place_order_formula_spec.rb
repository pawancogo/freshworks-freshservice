# frozen_string_literal: true

require 'integration_spec_helper'

# Integration tests for ServiceBot::Services::SrPlaceOrder with formula fields (Freddy / portal / MS Teams path).
# Mirrors expectations from catalog_item_service_request_formula_spec (place-request API) without modifying that file.
RSpec.describe 'ServiceBot SR creation with formula fields', type: :request do
  include ::Catalog::ItemHelper

  before_all do
    @account = make_account_current
  end

  let(:agent_user) { create(:user_agent) }
  # integration_spec_helper sets headers['Accept'] / ['Content-Type'] in before(:each, type: :request);
  # that requires a non-nil headers object — RSpec provides it via this let (see catalog_item_service_request_formula_spec).
  let(:headers) { {} }
  let(:category) { create_service_category }
  let(:freddy_feedback) do
    { trace_id: "trace-sb-formula-#{SecureRandom.hex(4)}", conversation_id: "conv-sb-#{SecureRandom.hex(4)}" }
  end

  describe 'ServiceBot::Services::SrPlaceOrder' do
    context 'when formula features are enabled' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        User.current = nil
      end

      it 'computes concat formula on {{name}} and stores formulas JSON like place-request', testID: 'TC-FORMULA-SR-SERVICEBOT-001' do
        make_account_current
        catalog_item = create_service_item(category.id)
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{name}}')"
        })
        catalog_item.fields = [formula_field]
        catalog_item.save!
        catalog_item.reload

        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present

        User.current = agent_user
        service = ServiceBot::Services::SrPlaceOrder.new(
          item: catalog_item,
          payload: { requester_email: agent_user.email },
          channel: :portal,
          freddy_feedback: freddy_feedback
        )
        expect(service.execute).to be(true), -> { service.all_errors.respond_to?(:full_messages) ? service.all_errors.full_messages.join(', ') : service.all_errors.to_s }
        ticket = service.service_request
        expect(ticket).to be_persisted
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        ext_value = requested_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        expect(ext_value.formulas).to be_present

        formula_value = ext_value.formulas[formula_field_obj.column_name]
        expect(formula_value).to be_present

        custom_values = requested_item.custom_field_values
        expect(custom_values[formula_field_obj.name]).to eq(formula_value)

        requested_item_reloaded = Catalog::RequestedItem.find(requested_item.id)
        v2_values = requested_item_reloaded.custom_field_v2_param_values
        expect(v2_values[formula_field_obj.api_name]).to eq(formula_value)
      end

      it 'computes concat formula using a custom text operand from the payload', testID: 'TC-FORMULA-SR-SERVICEBOT-002' do
        make_account_current
        catalog_item = create_service_item(category.id)
        operand_field_def = get_field({ type: :custom_text, label: 'sb_bot_note', required: false })
        catalog_item.fields = [operand_field_def]
        catalog_item.save!
        catalog_item.reload

        operand = catalog_item.flat_fields.reject(&:formula_field?).first
        expect(operand).to be_present
        operand_name_for_expr = operand.name.sub(/_\d+$/, '')

        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Note: ', '{{#{operand_name_for_expr}}}')"
        })
        existing_fields_as_json = catalog_item.fields.map(&:as_json)
        catalog_item.fields = existing_fields_as_json + [formula_field]
        catalog_item.save!
        catalog_item.reload

        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present

        note_text = 'operand from service bot'
        User.current = agent_user
        service = ServiceBot::Services::SrPlaceOrder.new(
          item: catalog_item,
          payload: { requester_email: agent_user.email, operand.name.to_sym => note_text },
          channel: :portal,
          freddy_feedback: freddy_feedback
        )
        expect(service.execute).to be(true), -> { service.all_errors.respond_to?(:full_messages) ? service.all_errors.full_messages.join(', ') : service.all_errors.to_s }

        ticket = service.service_request
        requested_item = ticket.requested_catalog_items.first
        ext_value = requested_item.requested_item_additional_value_ext
        formula_value = ext_value.formulas[formula_field_obj.column_name]
        expect(formula_value).to be_present
        expect(formula_value).to include(note_text)
      end
    end
  end
end
