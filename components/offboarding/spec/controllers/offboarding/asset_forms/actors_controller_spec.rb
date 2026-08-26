# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../offboarding_helper'

describe Offboarding::AssetForms::ActorsController do
  routes { Offboarding::Engine.routes }
  include OffboardingHelper
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    @account.clear_account_features_cache
    enable_offboarding_feature_and_flags
    @account.offboarding_asset_form.present? ? delete_all_actors_with_forms(@account.offboarding_asset_form) : @account.build_offboarding_asset_form(name: 'Offboarding Asset Form'.freeze).save!
    @account.reload
    login_admin
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  describe '#index' do
    it 'should list actors' do
      get :index, format: 'json'
      expect(response).to be_successful
    end

    it 'should call available_email_const' do
      obj = Offboarding::AssetForm.new()
      obj.available_email_const
    end

    it 'should call available_email_const with empty value false' do
      allow_any_instance_of(Offboarding::AssetForm).to receive(:dup).and_return([])
      obj = Offboarding::AssetForm.new()
      obj.available_email_const
    end
  end

  describe 'create actors' do
    it 'should create actor in the retrieval page' do
      post :create, params: { 'name': 'HR Manager', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'HR Manager'
    end

    it 'should create stakeholder in the retrieval page' do
      post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('actor', 'id').should_not be_nil
      json_response.dig('active').should be_eql false
      json_response.dig('actor', 'name').should be_eql 'Reporting Manager'
    end

    it 'should not create stakeholder in the retrieval page' do
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should not create stakeholder in the retrieval page with non_initiator as true' do
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should not create stakeholder in the retrieval page with email subject and message' do
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should not create stakeholder in the retrieval page with from email' do
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{
        'from_email': 'andrea@freshservice.com',
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should create stakeholder in the retrieval page with esm_enhanced_eof? as  true' do
      allow_any_instance_of(Account).to receive(:offboarding_actors_from_cache).with(instance_of(Offboarding::AssetForm)).and_return([{ id: 1, name: 'HR Manager', visible_initiator_fields: []}])
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:esm_enhanced_eof?).and_return(true)
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should create stakeholder in the retrieval page with reminder interval' do
      allow_any_instance_of(Account).to receive(:offboarding_actors_from_cache).with(instance_of(Offboarding::AssetForm)).and_return([{ id: 1, name: 'HR Manager', visible_initiator_fields: []}])
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :update, params: { id: 1, 'name': 'reporting manage123', 'email':{
        'reminder_checked': 'true',
        'interval': '24',
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>',
        'options': ''
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should not create stakeholder in the retrieval page' do
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :create, params: { 'name': 'RM', 'email':{
        'from_email': 'andrea@freshservice.com',
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should create stakeholder in the retrieval page with having cache of one ini' do
      allow_any_instance_of(Account).to receive(:offboarding_actors_from_cache).with(instance_of(Offboarding::AssetForm)).and_return([{ id: 1, name: 'HR Manager', visible_initiator_fields: []}])
      allow_any_instance_of(Offboarding::ServiceObjects::Actor).to receive(:non_initiator?).and_return(true)
      build_asset_and_offboarding_form
      post :update, params: { id: 1, actor_id: 1, 'name': 'RM', 'email':{
        'from_email': 'andrea@freshservice.com',
        'subject': 'Employee Offboarding Request - {{cf_employee_name}}',
        'message': '<p>Hi, <br><br>Please review the <a href=\'{{stakeholder_form_url}}\'> offboarding form</a> and mark whether the assets used by the employee are to be retrieved or transferred to a different employee.<br><br>Thanks.</p>'
      }, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
    end

    it 'should create stakeholder' do
        allow_any_instance_of(Account).to receive(:offboarding_actors_from_cache).with(instance_of(Offboarding::AssetForm)).and_return([{ id: 3, visible_initiator_fields: []}])
        allow_any_instance_of(Offboarding::AssetForm).to receive(:initiator_fields).and_return([{ id: 1, name: 'Reporting Manager', active: true, internal: true }])
        post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
        expect(response).to be_successful
      end
  end

  describe 'delete actors' do
    it 'should delete actor in the retrieval page' do
      build_asset_form
      delete :destroy, format: 'json', params: { id: 2 }
      expect(response).to be_successful
    end

    it 'should not delete initiator actor in the retrieval page' do
      create_actors(@account.offboarding_asset_form)
      delete :destroy, format: 'json', params: { id: 1 }
      expect(response).not_to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('description').should be_eql 'Validation failed'
      json_response.dig('errors').first.dig('code').should be_eql 'invalid_value'
    end
  end

  describe 'update actors' do
    before(:each) do
      build_form
      delete_all_actors_with_forms
      create_v2_fields_and_actors
    end

    it 'should update the visible initiator fields' do
      asset_form = build_asset_form
      intiator_form = @account.employee_offboarding_form
      asset_form.actors.last[:visible_initiator_fields] = intiator_form.form_data[:fields].keys.map { |f| f.split('.')[1] }
      put :update, params: { id: 2, visible_initiator_fields: asset_form.actors.last[:visible_initiator_fields].to_json, name: asset_form.actors.last[:name]}, format: 'json'
      response.should be_successful
    end

    it 'should update the actor name' do
      asset_form = build_asset_form
      intiator_form = @account.employee_offboarding_form
      asset_form.actors.last[:visible_initiator_fields] = intiator_form.form_data[:fields].keys.map { |f| f.split('.')[1] }
      put :update, params: { id: 2, name: 'Stakeholder Updated'}, format: 'json'
      response.should be_successful
    end
  end
end
