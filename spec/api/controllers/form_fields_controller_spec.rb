# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormFieldsController, type: :controller, v2_controller: true do
  include Ticket::TicketFieldsSpecHelper

  before do
    setup
    @valid_params = {
      fields: [
        {
          'label': 'text field 1',
          'field_type': 'custom_text',
          'module_name': 'ticket'
        },
        {
          'label': 'number field 1',
          'field_type': 'custom_number',
          'module_name': 'ticket'
        }
      ]
    }
  end

  before_all do
    @account.reload
  end

  describe 'POST #create' do
    it 'creates form fields successfully' do
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)).to eq({ 'message' => 'success' })
    end

    it 'it should not create ws_field_mappings for default_workspace type fields but not for other fields' do
      @valid_params[:fields].first[:field_type] = 'default_workspace'
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)).to eq({ 'message' => 'success' })
      first_created_field = @account.ticket_fields.where(label: 'text field 1', field_type: 'default_workspace').last
      second_created_field = @account.ticket_fields.where(label: 'number field 1', field_type: 'custom_number').last
      expect(Helpdesk::TicketFieldWsMapping.where(field_id: first_created_field.id).count).to eq(0)
      expect(Helpdesk::TicketFieldWsMapping.where(field_id: second_created_field.id).count).to eq(1)
    end

    it 'should create other module fields' do
      change_field_hash = [{ label: 'number field 2', field_type: 'custom_number', module_name: 'change' }]
      allow_any_instance_of(Itil::ChangeFieldService).to receive(:create_field).and_return(true)
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: change_field_hash }, format: :json
      expect(response).to have_http_status(:success)
    end

    it 'returns error for duplicate fields' do
      create_custom_field_ticket('text_field_1', :text)
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to include(
        {
          'field' => 'text field 1',
          'message' => 'Field name already exists',
          'code' => 'duplicate_field'
        }
      )
    end

    it 'returns error for duplicate fields Instance Management Excpetion' do
      allow_any_instance_of(FormFieldService).to receive(:call).and_raise(InstanceManagement::Exceptions::NameTakenException)
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to include(
        {
          'field' => 'text field 1',
          'message' => 'Field name already exists',
          'code' => 'duplicate_field'
        }
      )
    end

    it 'returns error for if fields limit reached' do
      errors = double('errors', full_messages: ['Fields Limit reached'])

      # Record double with class stubbed to respond to i18n_scope
      record = double('record', errors: errors)
      record_class = double('record_class', i18n_scope: :activerecord)
      allow(record).to receive(:class).and_return(record_class)

      exception = ActiveRecord::RecordInvalid.new(record)
      allow(exception).to receive(:message).and_return('Validation failed: Fields Limit reached')

      allow_any_instance_of(FormFieldService).to receive(:call).and_raise(exception)

      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to include(
        {
          'field' => 'text field 1',
          'message' => 'Fields limit reached',
          'code' => 'fields_max_limit'
        }
      )
    end

    it 'should not return error for Active Record Error other than Fields Limit reached error' do
      errors = double('errors', full_messages: ['Fields Limit reached'])

      # Record double with class stubbed to respond to i18n_scope
      record = double('record', errors: errors)
      record_class = double('record_class', i18n_scope: :activerecord)
      allow(record).to receive(:class).and_return(record_class)

      exception = ActiveRecord::RecordInvalid.new(record)
      allow(exception).to receive(:message).and_return('Validation failed: Other error')

      allow_any_instance_of(FormFieldService).to receive(:call).and_raise(exception)

      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json
      expect(response).to have_http_status(:success)
    end

    it 'returns unknown error' do
      allow_any_instance_of(FormFieldService).to receive(:call).and_raise(StandardError)
      post :create, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, fields: @valid_params[:fields] }, format: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to include(
        {
          'field' => 'text field 1',
          'message' => 'An unknown error occurred',
          'code' => 'unknown_error'
        }
      )
    end
  end
end
