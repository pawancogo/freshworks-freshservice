# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../offboarding_helper'

describe Offboarding::SoftwareForms::ActorsController do
  routes { Offboarding::Engine.routes }

  include OffboardingHelper
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    @account.clear_account_features_cache
    enable_offboarding_feature_and_flags
    @account.offboarding_software_form.present? ? delete_all_actors_with_forms(@account.offboarding_software_form) : @account.build_offboarding_software_form(name: 'Offboarding Software Form'.freeze).save!
    @account.reload
    login_admin
    @initiator_id = Offboarding::Constants::INITIATOR
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  describe '#index' do
    it 'should list actors' do
      get :index, format: 'json'
      expect(response).to be_successful
    end
  end

  describe 'create actors' do
    it 'should create actor in the retrieval page' do
      post :create, params: { 'name': 'HR Manager', 'email':{}, 'visible_initiator_fields': [] }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'HR Manager'
    end

    it 'creation of stakeholder in the retrieval page should fail' do
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:success?).and_return(false)
      post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [] }, format: :json
      expect(response).not_to be_successful
    end

    it 'should create stakeholder in the retrieval page' do
      post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [] }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'Reporting Manager'
    end

    it 'should not create actor of same name' do
      create_actors(@account.offboarding_software_form)
      post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [] }, format: :json
      expect(response).not_to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('description').should be_eql 'Validation failed'
      json_response.dig('errors').first.dig('code').should be_eql 'invalid_value'
    end
  end

  describe 'update actors' do
    it 'should update actor name in the retrieval page' do
      build_software_form
      put :update, format: 'json', params: { id: 2, name: 'Copy Test Actor' }
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'Copy Test Actor'
    end

    it 'should update actor name in the retrieval page' do
      build_software_form
      put :update, format: 'json', params: { id: 2, name: 'Copy Test Actor' }
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'Copy Test Actor'
      put :update, format: 'json', params: { id: 2, name: 'Test Actor' }
      expect(response).to be_successful
    end

    it 'updation of actor name in the retrieval page should fail' do
      build_software_form
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:success?).and_return(false)
      put :update, format: 'json', params: { id: 2, name: 'Copy Test Actor' }
      expect(response).not_to be_successful
    end

    it 'updation of actor name in the retrieval page with field data' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      form_data = [{'id' => 'd19ac97d-9977-4300-9be9-a38e3e64a8ec', 'name' => 'cf_employee_name', 'type' => 1001, 'label' => 'Employee Name', 'text' => 'yknk6oio0ec9vb27gu8x', 'value' => 'Cum quisquam deleniti incidunt sit sit.', 'field_options' => {}}, {'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 501, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'true', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}, {'id' => 'd19ac97d-9977-4300-9be9-a38e3e64a8ec', 'name' => 'cf_employee_name', 'type' => 1012, 'label' => 'Employee Email', 'text' => 'yknk6oio0ec9vb27gu8x', 'value' => 'test@yopmail.com', 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'false', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}, {'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 502, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'true', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}]
      put :update, format: 'json', params: { id: @initiator_id, name: 'Copy Test Actor', fields: form_data.to_json }
      expect(response).to be_successful
    end

    it 'updation of actor name in the retrieval page with dynamic section data' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      form_data = [{'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 502, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'false', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}]
      put :update, format: 'json', params: { id: @initiator_id, name: 'Copy Test Actor', fields: form_data.to_json }
      expect(response).to be_successful
    end

    it 'updation of actor name in the retrieval page with no field data' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      form_data = []
      put :update, format: 'json', params: { id: @initiator_id, name: 'Copy Test Actor', fields: form_data.to_json }
      expect(response).to be_successful
    end

    it 'should fail to update fields with invalid data' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      form_data = [{'id' => 'd19ac97d-9977-4300-9be9-a38e3e64a8ec', 'deleted' => true,  'name' => 'cf_employee_name', 'type' => 1001, 'label' => 'Employee Name', 'text' => 'yknk6oio0ec9vb27gu8x', 'value' => 'Cum quisquam deleniti incidunt sit sit.', 'field_options' => {}, 'fields' => [{ 'deleted' => false, 'fields' => [], 'id' => '7ba080a9-86c4-439f-92dc-76eed8571119'}]}]
      put :update, format: 'json', params: { id: 2, name: 'Copy Test Actor', fields: form_data.to_json}
      expect(response).not_to be_successful
    end

    it 'should update deleted fields ' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      form_data = [{'id' => 'd19ac97d-9977-4300-9be9-a38e3e64a8ec', 'name' => 'cf_employee_name', 'type' => 1001, 'deleted' => true, 'label' => 'Employee Name', 'text' => 'yknk6oio0ec9vb27gu8x', 'value' => 'Cum quisquam deleniti incidunt sit sit.', 'field_options' => {}}, {'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 501, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'true', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}, {'id' => 'd19ac97d-9977-4300-9be9-a38e3e64a8ec', 'name' => 'cf_employee_name', 'type' => 1012, 'label' => 'Employee Email', 'text' => 'yknk6oio0ec9vb27gu8x', 'value' => 'test@yopmail.com', 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'false', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}, {'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 502, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'true', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}]
      put :update, format: 'json', params: { id: @initiator_id, name: 'Copy Test Actor', fields: form_data.to_json }
      expect(response).to be_successful
    end
  end

  describe 'delete actors' do
    it 'should delete actor in the retrieval page' do
      build_software_form
      delete :destroy, format: 'json', params: { id: 2 }
      expect(response).to be_successful
    end

    it 'deletion of actor in the retrieval page should fail' do
      build_software_form
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:success?).and_return(false)
      delete :destroy, format: 'json', params: { id: 2 }
      expect(response.status).to eq(204)
    end
  end

  describe 'show actors' do
    it 'should show actor in the retrieval page' do
      build_software_form
      get :show, format: 'json', params: { id: 2 }
      response.should be_successful
    end
  end

  describe 'rename stakeholder field' do
    it 'should rename stakeholder field' do
      build_software_form
      service = @account.employee_offboarding_form.actor_service
      service.rename_stakeholder_field({name: 'actor_2', label: 'test'})
      expect(response).to be_successful
    end

    it 'should not rename stakeholder field' do
      build_software_form
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:success?).and_return(false)
      service = @account.employee_offboarding_form.actor_service
      service.rename_stakeholder_field({name: 'actor_2', label: 'test'})
    end

    it 'multi_select_limit_validation for lookup fields' do
      @account.employee_offboarding_form.update_active(true)
      build_software_form
      field = {'id' => 'f62ef7fc-ffa9-45a1-aa8f-888e13663d85', 'name' => 'actor_2', 'type' => 502, 'label' => 'Reporting Manager', 'text' => 'zknmhb7y53stfxmnqaoo', 'value' => '5', 'datasource' => 5, 'field_options' => {'visible_in_portal' => 'true', 'internal' => 'false', 'visible_in_public' => 'false', 'data_source' => 5, 'bot_question' => '', 'link' => '/lookup_choices', 'conditions' => '[]'}}
      form_data = Array.new(21, field)
      put :update, format: 'json', params: { id: @initiator_id, name: 'Copy Test Actor', fields: form_data.to_json }
      expect(response).not_to be_successful
    end
  end
end
