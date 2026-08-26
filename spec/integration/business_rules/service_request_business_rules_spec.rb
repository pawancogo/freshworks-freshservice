# frozen_string_literal: true

RSpec.describe 'API Service Request Business Rules', type: :request do
  include Catalog::ItemHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') } # Admin user with full access
  let(:headers) { {} }
  let(:category) { create_service_category(nil, account_id: Account.current.id) }

  before do
    make_account_current
    enable_feature(:business_rules)
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
  end

  describe 'POST /api/_/service_request_business_rules' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    end

    context 'Attachment field conditions' do
      let(:item_with_attachment) do
        item = create_service_item(category.id)
        attachment_field = get_field(type: :custom_attachment, label: 'Test Attachment')
        item.fields = [attachment_field]
        item.save!
        item.reload
        item
      end

      it 'verifies admin can validate presence of an attachment using Is empty condition', testID: %w(61791880 61791846 61791908) do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = {
          all: [{
            name: attachment_field.name,
            operator: 'is_empty',
            evaluate_on: 'service_request'
          }]
        }
        action_data = { action: [{ property: 'message', value: 'Attachment is required' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Is Empty',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 is_validation: true,
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - Attachment Is Empty')
        expect(json.dig('business_rule', 'condition_data', 'all').first['operator']).to eq('is_empty')
      end

      it 'verifies admin can validate presence of an attachment using Is not empty condition', testID: '61791845' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = {
          all: [{
            name: attachment_field.name,
            operator: 'is_not_empty',
            evaluate_on: 'service_request'
          }]
        }
        action_data = { action: [{ property: 'message', value: 'Attachment is present' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Is Not Empty',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 is_validation: true,
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - Attachment Is Not Empty')
        expect(json.dig('business_rule', 'condition_data', 'all').first['operator']).to eq('is_not_empty')
      end
    end

    context 'Formula field conditions' do
      let(:item_with_formula) do
        item = create_service_item(category.id)
        text_field = get_field(type: :custom_text, label: 'Reference Field')
        item.fields = [text_field]
        item.save!
        item.reload
        text_field_name = item.flat_fields.reject(&:formula_field?).first.name
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Value: ', '{{#{text_field_name}}}')",
          label: 'Formula Field'
        })
        item.fields = item.fields.as_json + [formula_field]
        item.save!
        item.reload
        item
      end

      it 'verifies admin can use formula fields in conditions', testID: %w(61791847 61791848 61791881 61791908) do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        condition_data = {
          all: [{
            name: formula_field.name,
            operator: 'is',
            value: 'test',
            evaluate_on: 'service_request'
          }]
        }
        allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        action_data = { action: [{ property: 'message', value: 'Formula field condition' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Formula Field Condition',
                 description: 'Test description',
                 item_id: item_with_formula.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 is_validation: true,
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - Formula Field Condition')
      end

      it 'validates perform on action is disabled when a formula field is configured in the conditions', testID: '61791849' do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        condition_data = {
          all: [{
            name: formula_field.name,
            operator: 'is',
            value: 'test',
            evaluate_on: 'service_request'
          }]
        }
        action_data = { action: [{ name: ['test_field'], property: 'show' }] }
        allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Formula Field Invalid Action',
                 description: 'Test description',
                 item_id: item_with_formula.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
      end
    end

    context 'RTE field actions' do
      let(:item_with_rte) do
        item = create_service_item(category.id)
        item.fields = [get_field(type: :custom_rich_text, label: 'Test RTE Field')]
        item.save!
        item.reload
        item
      end

      it 'verifies admin can use RTE fields in actions', testID: %w(61791850 61791908) do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Field Action',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - RTE Field Action')
      end

      it 'verifies Show action for RTE fields', testID: '61791853' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Show',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('show')
      end

      it 'verifies Hide action for RTE fields', testID: '61791854' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'hide' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Hide',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('hide')
      end

      it 'verifies Enable action for RTE fields', testID: '61791855' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'enable' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Enable',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('enable')
      end

      it 'verifies Disable action for RTE fields', testID: '61791856' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'disable' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Disable',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('disable')
      end

      it 'verifies Mandate action for RTE fields', testID: '61791857' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'mandate' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Mandate',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('mandate')
      end

      it 'verifies Non-mandate action for RTE fields', testID: '61791858' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [rte_field.name], property: 'non_mandate' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - RTE Non-mandate',
                 description: 'Test description',
                 item_id: item_with_rte.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('non_mandate')
      end
    end

    context 'Attachment field actions' do
      let(:item_with_attachment) do
        item = create_service_item(category.id)
        item.fields = [get_field(type: :custom_attachment, label: 'Test Attachment')]
        item.save!
        item.reload
        item
      end

      it 'verifies admin can use attachment fields in actions', testID: '61791851' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Field Action',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - Attachment Field Action')
      end

      it 'verifies Show action for attachment fields', testID: '61791859' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Show',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('show')
      end

      it 'verifies Hide action for attachment fields', testID: '61791860' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'hide' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Hide',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('hide')
      end

      it 'verifies Enable action for attachment fields', testID: '61791861' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'enable' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Enable',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('enable')
      end

      it 'verifies Disable action for attachment fields', testID: '61791862' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'disable' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Disable',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('disable')
      end

      it 'verifies Mandate action for attachment fields', testID: '61791863' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'mandate' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Mandate',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('mandate')
      end

      it 'verifies Non-mandate action for attachment fields', testID: '61791864' do
        attachment_field = item_with_attachment.attachment_fields.first
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [attachment_field.name], property: 'non_mandate' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Attachment Non-mandate',
                 description: 'Test description',
                 item_id: item_with_attachment.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('non_mandate')
      end
    end

    context 'Formula field actions' do
      let(:item_with_formula) { create_service_item_with_formula_field(category.id) }
      before(:each) do
        allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
      end

      it 'verifies admin can use formula fields in actions', testID: '61791852' do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [formula_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Formula Field Action',
                 description: 'Test description',
                 item_id: item_with_formula.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'name')).to eq('Test BR - Formula Field Action')
      end

      it 'verifies Show/Hide operation is allowed for formula fields in actions', testID: %w(61791865 61791866) do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [formula_field.name], property: 'hide' }, { name: [formula_field.name], property: 'show' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Formula Hide',
                 description: 'Test description',
                 item_id: item_with_formula.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.dig('business_rule', 'action_data', 'action').first['property']).to eq('hide')
      end

      it 'verifies mandate operation is not allowed for formula fields in actions', testID: '61791884' do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        condition_data = { all: [{ name: 'quantity', operator: 'is', value: '1', evaluate_on: 'current_entity' }] }
        action_data = { action: [{ name: [formula_field.name], property: 'mandate' }] }
        post '/api/_/service_request_business_rules',
             params: {
               service_request_business_rule: {
                 name: 'Test BR - Formula Hide',
                 description: 'Test description',
                 item_id: item_with_formula.id,
                 module_type: 'service_request',
                 user_type: 'agent',
                 form_type: 'new_form',
                 rule_type: 'client_side',
                 state: 'draft',
                 condition_data: condition_data,
                 action_data: action_data
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe 'GET /api/_/ws/2/service_request_business_rules/filter_component_source_data' do
    context 'when service item has attachment field' do
      let(:item_with_attachment) do
        item = create_service_item(category.id)
        attachment_field = get_field(type: :custom_attachment, label: 'Test Attachment')
        item.fields = [attachment_field]
        item.save!
        item.reload
        item
      end

      it 'validates service item with attachment field type is listed', testID: '61791905' do
        attachment_field = item_with_attachment.attachment_fields.first
        get "/api/_/ws/#{Workspace.primary_workspace_display_id}/service_request_business_rules/filter_component_source_data",
            params: { modules: ['service_request'], item_id: item_with_attachment.id },
            headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        sr_module = json.find { |mod| mod['name'] == 'service_request' }
        expect(sr_module).to be_present
        field_in_response = sr_module['choices'].find { |f| f['name'] == attachment_field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['label']).to eq(attachment_field.label)
      end
    end

    context 'when service item has RTE field' do
      let(:item_with_rte) { create_service_item_with_rte_field(category.id) }

      it 'validates service item with RTE field type is listed', testID: '61791906' do
        rte_field = item_with_rte.flat_fields.find(&:rich_text_field?)
        get "/api/_/ws/#{Workspace.primary_workspace_display_id}/service_request_business_rules/filter_component_source_data",
            params: { modules: ['service_request'], item_id: item_with_rte.id },
            headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        sr_module = json.find { |mod| mod['name'] == 'service_request' }
        expect(sr_module).to be_present
        field_in_response = sr_module['choices'].find { |f| f['name'] == rte_field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['label']).to eq(rte_field.label)
      end
    end

    context 'when service item has formula field' do
      let(:item_with_formula) { create_service_item_with_formula_field(category.id) }

      it 'validates service item with formula field type is listed', testID: '61791907' do
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        get "/api/_/ws/#{Workspace.primary_workspace_display_id}/service_request_business_rules/filter_component_source_data",
            params: { modules: ['service_request'], item_id: item_with_formula.id },
            headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        sr_module = json.find { |mod| mod['name'] == 'service_request' }
        expect(sr_module).to be_present
        field_in_response = sr_module['choices'].find { |f| f['name'] == formula_field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['label']).to eq(formula_field.label)
      end
    end
  end
end
