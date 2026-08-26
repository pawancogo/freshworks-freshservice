# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

describe Offboarding::InitiatorFormsController do
  include EmployeeOnboardingHelper
  include OffboardingHelper
  routes { Offboarding::Engine.routes }
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    enable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.reload
    @ofb_form ||= @account.employee_offboarding_form
    login_admin
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  describe '#index' do
    routes { Offboarding::Engine.routes }

    it 'should get initiator page flags' do
      get :show, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('initiator_form_active').should_not be_nil
      json_response.dig('asset_form_active').should_not be_nil
      json_response.dig('software_form_active').should_not be_nil
    end

    it 'should update flags in the initiator page' do
      put :update, params: { "initiator_form_active": true,
                             "asset_form_active": false,
                             "software_form_active": false,
                             "asset_ticket_creation": true,
                             "software_ticket_creation": false,
                             "active_stakeholder_id": 1,
                             "groups": {}
      }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('initiator_form_active').should_not be_nil
      json_response.dig('initiator_form_active').should be_eql true
      json_response.dig('asset_form_active').should be_eql false
      json_response.dig('software_form_active').should be_eql false
    end

    it 'should update flags in the initiator page with active_stakeholder_id as initiator id' do
      build_asset_and_offboarding_form
      put :update, params: { "initiator_form_active": true,
                             "asset_form_active": false,
                             "software_form_active": false,
                             "asset_ticket_creation": true,
                             "software_ticket_creation": false,
                             "active_stakeholder_id": 1,
                             "modified_stakeholder_id": 2,
                             "groups": {}
      }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('initiator_form_active').should_not be_nil
      json_response.dig('initiator_form_active').should be_eql true
      json_response.dig('asset_form_active').should be_eql false
      json_response.dig('software_form_active').should be_eql false
    end

    it 'should update flags in the initiator page with active_stakeholder_id as second stakeholder id' do
      build_asset_and_offboarding_form
      put :update, params: { "initiator_form_active": true,
                             "asset_form_active": false,
                             "software_form_active": false,
                             "asset_ticket_creation": true,
                             "software_ticket_creation": false,
                             "active_stakeholder_id": 2,
                             "modified_stakeholder_id": 2,
                             "groups": {}
      }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('initiator_form_active').should_not be_nil
      json_response.dig('initiator_form_active').should be_eql true
      json_response.dig('asset_form_active').should be_eql false
      json_response.dig('software_form_active').should be_eql false
    end

    it 'should update flags in the initiator page with asset for as active' do
      build_asset_and_offboarding_form
      allow(Offboarding::InitiatorForm).to receive(:bulk_update_fields).and_raise(StandardError)
      put :update, params: { "initiator_form_active": true,
                             "asset_form_active": true,
                             "software_form_active": false,
                             "asset_ticket_creation": true,
                             "software_ticket_creation": false,
                             "active_stakeholder_id": 2,
                             "modified_stakeholder_id": 2,
                             "groups": {}
      }, format: :json
      expect(response).to be_successful
    end

    it 'should update groups in the initiator page' do
      @account.employee_offboarding_form.clear_eof_groups
      put :update, params: { 'agent': [@account.groups.first.id, @account.groups.last.id ],
                             'requester': [@account.requester_groups.first.id, @account.requester_groups.last.id] }, format: :json
      parsed_response = JSON.parse(response.body)
      parsed_response.dig('groups', 'agent')&.first&.dig('value').should be_eql @account.groups.first.name
      parsed_response.dig('groups', 'agent')&.last&.dig('id').should be_eql @account.groups.last.id
      expect(response).to be_successful
    end

    it 'should render email notification subject template with appropriate placeholder' do
      service_object = Offboarding::ServiceObjects::Actor.new(params: {actor_id: 1})
      result = service_object.send(:default_subject)
      expect(result).to include('{{cf_employee_name}}')
      expect(response).to be_successful
    end

    it 'should not list actors info when form is destroyed' do
      Account.current.employee_offboarding_form.destroy
      service_object = Offboarding::ServiceObjects::Actor.new(params: {actor_id: 1})
      result = service_object.info
      expect(result).to be_nil
    end

    it 'should render default email template message' do
      service_object = Offboarding::ServiceObjects::Actor.new(params: {actor_id: 1})
      result = service_object.send(:default_message)
      expected_message = '<p>Hi, <br><br>Please review the <a href = "{{stakeholder_form_url}}" > offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      expect(result).to eq(expected_message)
    end

    it 'should load default email template by type' do
      service_object = Offboarding::ServiceObjects::Actor.new(params: {actor_id: 1})
      service_object.send(:load_email_template_by_type)
      expect(response).to be_successful
    end

    it 'should update with fields' do
      new_fields = [{ label: '#########', column_name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: 'actor_1', action: 'create' }, { label: '@@@@@@@@', column_name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: 'actor_1', action: 'create' }]
      put(:update, params: construct_params(id: 1, fields: retrieve_json_fields(new_fields).to_json)[:params])
      assert_response(200)
    end

    it 'should call offboarding_engine.url_for' do
      expect(controller).to receive_message_chain(:offboarding_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end

  end

  def enable_offboarding_feature_and_flags
    @account.features.offboarding.create
    account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
    account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
    account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
    @account.employee_offboarding_form.clear_eof_groups
  end

  def disable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.features.offboarding.destroy
    @account.employee_offboarding_form.destroy!
  end

end
