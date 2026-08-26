# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RecipeTemplateFieldsController, type: :controller, v2_controller: true do
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceTestHelper

  before do
    setup
  end

  before_all do
    @account.reload
  end

  let(:template_key) { RecipeTemplateConstants::DEFAULT_TEMPLATE_FIELDS.keys.first }
  let(:expected_field) { RecipeTemplateConstants::DEFAULT_TEMPLATE_FIELDS[template_key].map(&:deep_stringify_keys) }

  describe 'GET #missing_fields' do

    it 'returns the error when there is invalid template key pased' do
      get :missing_fields, params: { template_key: 'invalid_key' }, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eq('Invalid template key')
    end

    it 'returns the missing field when the ticket field label is not present across any workspaces', testId: '61733432' do
      get :missing_fields, params: { template_key: template_key }, format: :json
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)).to match_array(expected_field)
    end

    it 'returns the empty missing field array when the ticket field label is present in particular  workspaces', testId: '61733435' do
      template_field = expected_field.first
      create_custom_field_ticket(template_field['label'], :text, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      get :missing_fields, params: { template_key: template_key }, format: :json
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)).to match_array([])
    end

    it 'returns the missing field array when the ticket field label is not present in that particular  workspaces', testId: '61733435' do
      new_ws = create_workspace({ name: Faker::Lorem.word })
      template_field = expected_field.first
      create_custom_field_ticket(template_field['label'], :text, { workspace_id: new_ws.display_id })
      get :missing_fields, params: { template_key: template_key }, format: :json
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)).to match_array(expected_field)
    end

  end
end
