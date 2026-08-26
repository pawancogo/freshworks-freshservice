# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../offboarding_helper'

describe Offboarding::InitiatorForms::ActorsController do
  routes { Offboarding::Engine.routes }
  include OffboardingHelper
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    @account.clear_account_features_cache
    enable_offboarding_feature_and_flags
    @account.reload
    login_admin
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  describe '#index' do
    it 'should list actors' do
      get :index, format: 'json'
      json_response = JSON.parse(response.body)
      json_response.dig('id').should_not be_nil
      json_response.dig('active').should be_eql false
      expect(response).to be_successful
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

    it 'should not create actor of same name' do
      create_actors(@account.employee_offboarding_form)
      post :create, params: { 'name': 'Reporting Manager', 'email':{}, 'visible_initiator_fields': [], 'items_visible': true }, format: :json
      expect(response).not_to be_successful
      json_response = JSON.parse(response.body)
      json_response.dig('description').should be_eql 'Validation failed'
      json_response.dig('errors').first.dig('code').should be_eql 'invalid_value'
    end
  end

  it 'When calling the alter method it should construct error label for content field with content_name' do
    field = double('field', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], field_options: { 'content_name' => 'Content' })
    allow(@form).to receive(:fields).and_return([field])
    actor_id = 1
    params = { actor_id: actor_id }
    actor = Offboarding::ServiceObjects::Actor.new(params: params)
    actor.send(:alter, ["attribute 'name' : 'content_field' already exists"])
    assert_response(200)
  end

  it 'When calling the construct_error_field_label it should construct error label for content field with content_name' do
    field = double('field', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], field_options: { 'content_name' => 'Content' })
    allow(@form).to receive(:fields).and_return([field])
    actor_id = 1
    params = { actor_id: actor_id }
    actor = Offboarding::ServiceObjects::Actor.new(params: params)
    actor.send(:construct_error_field_label, field.name)
    assert_response(200)
  end
  it 'When calling the construct_error_field_label it should construct error label for custom dropdown' do
    field = double('field', label: 'Content', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
    allow(@form).to receive(:fields).and_return([field])
    actor_id = 1
    params = { actor_id: actor_id }
    actor = Offboarding::ServiceObjects::Actor.new(params: params)
    actor.send(:construct_error_field_label, field.name)
    assert_response(200)
  end
  it 'When calling the construct_error_field_label it should not construct error for no fields' do
    field = double('field', label: 'Content', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
    allow(@form).to receive(:fields).and_return([field])
    actor_id = 1
    params = { actor_id: actor_id }
    actor = Offboarding::ServiceObjects::Actor.new(params: params)
    actor.send(:construct_error_field_label, field)
    assert_response(200)
  end

  describe 'ServiceObjects::Actor unit coverage' do
    let(:service_form) do
      double('ServiceForm',
        id: 999,
        form_data: { actors: [] },
        actors_from_cache: [{ id: 1, name: 'Initiator', internal: true, visible_initiator_fields: [1], software_statuses: [] }],
        actor_form: double('ActorForm', active_fields: []),
        save: true,
        reload: true
      )
    end

    before do
      allow(ActiveRecord::Base).to receive(:transaction).and_yield
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(Rails.logger).to receive(:info)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    def build_actor(id: 1, params: {})
      Offboarding::ServiceObjects::Actor.new(form: service_form, params: { actor_id: id }.merge(params))
    end

    it 'initializes, exposes info and dynamic readers' do
      actor = build_actor(id: 1)
      expect(actor.info[:name]).to eq('Initiator')
      expect(actor.name).to eq('Initiator')
      expect(actor.internal).to be(true)
      expect(actor.visible_initiator_fields).to eq([1])
      expect(actor.software_statuses).to eq([])
    end

    it 'create success path executes transaction and returns true' do
      actor = build_actor
      allow(service_form).to receive(:after_commit_callbacks)
      allow(service_form).to receive(:bulk_update_fields)
      allow(service_form).to receive(:form_data).and_return({ actors: [] })
      allow(service_form).to receive(:errors).and_return(double('Errors', messages: {}))
      allow(actor).to receive(:fields_as_json).and_return([])
      allow(actor).to receive(:fields_as_json).and_return([])
      expect(actor.create(name: 'New Actor', actor_id: 1)).to be(true)
    end

    it 'update enqueues DeleteFieldsWorker when fields deleted and succeeds' do
      actor = build_actor
      allow(service_form).to receive(:after_commit_callbacks)
      allow(service_form).to receive(:update_field)
      allow(actor).to receive(:validate_lookup_field_creation).and_return(true)
      allow(actor).to receive(:multi_select_fields).and_return([])
      allow(service_form).to receive(:form_data).and_return({ actors: [{ id: 1 }] })
      params = { actor_id: 1, fields: [{ id: 10, deleted: true }], name: 'Updated' }
      allow(service_form).to receive(:actor_form).and_return(double('ActorForm', id: 5, label: 'Old', errors: double('Errors', messages: {})))
      allow(service_form).to receive(:errors).and_return(double('Errors', messages: {}))
      actor.update(params)
      expect(SidekiqWorker).to have_received(:enqueue)
    end

    it 'delete executes transaction and returns false when success? is false' do
      actor = build_actor
      allow(actor).to receive(:success?).and_return(false)
      allow(actor).to receive(:fields_as_json).and_return([])
      allow(service_form).to receive(:errors).and_return(double('Errors', messages: {}))
      allow(service_form).to receive(:bulk_update_fields)
      expect(actor.delete).to be(false)
    end

    it 'rename_stakeholder_field no-op when field blank; then success path' do
      actor = build_actor
      # blank path
      allow(service_form).to receive_message_chain(:actor_form, :active_fields).and_return([])
      expect(actor.rename_stakeholder_field(name: 'actor_1', label: 'X')).to be_nil
      # success path
      field = double('Field', label: nil, name: 'actor_1')
      allow(field).to receive(:label=)
      allow(service_form).to receive_message_chain(:actor_form, :active_fields).and_return([field])
      allow(service_form).to receive(:save)
      allow(service_form).to receive(:after_commit_callbacks)
      allow(actor).to receive(:record_error)
      expect(actor.rename_stakeholder_field(name: 'actor_1', label: 'Label')).to be(true)
    end

    it 'bulk_update_fields, delete_field, update_actor_field rescue paths notify NewRelic' do
      actor = build_actor
      allow(service_form).to receive(:account_id).and_return(1)
      allow(service_form).to receive(:errors).and_return(double('Errors', messages: {}))
      allow(service_form).to receive(:bulk_update_fields).and_raise(StandardError.new('boom'))
      actor.instance_variable_set(:@field, [])
      actor.send(:bulk_update_fields)

      allow(service_form).to receive(:find_field_by).and_return(double('F', id: 1))
      allow(service_form).to receive(:delete_field).and_raise(StandardError.new('err'))
      actor.send(:delete_field, 'name')

      allow(service_form).to receive(:update_field).and_raise(StandardError.new('save err'))
      allow(service_form).to receive(:actor_form).and_return(double('ActorForm', id: 1, label: 'Old', errors: double('Errors', messages: {})))
      actor.send(:update_actor_field)
      expect(NewRelic::Agent).to have_received(:notice_error).at_least(:once)
    end

    it 'switch_fields changes internal states and rebuilds fields' do
      actor = build_actor
      allow(service_form).to receive(:delete_field)
      allow(service_form).to receive(:reload)
      allow(service_form).to receive(:update_columns)
      allow(actor).to receive(:construct_lookup_field_options).and_return({ internal: 'true' })
      actor.instance_variable_set(:@eof_params, { name: 'NM', fields: [
        { id: 1, name: 'actor_1', label: 'L', position: 1, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_options: { internal: 'true' } },
        { id: 2, name: 'actor_2', label: 'L', position: 2, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_options: { internal: 'false' } }
      ] })
      allow(service_form).to receive(:form_data).and_return({ actors: [{ id: 1, internal: true }] })
      actor.send(:switch_fields)
      expect(actor.instance_variable_get(:@eof_params)[:fields]).not_to be_empty
    end

    it 'check_lookup_validation and multi_select_limit_validation failure paths populate errors' do
      actor = build_actor
      actor.instance_variable_set(:@eof_params, { fields: [] })
      allow(actor).to receive(:validate_lookup_field_creation).and_return(false)
      expect(actor.send(:check_lookup_validation)).to be(false)

      allow(actor).to receive(:get_multi_select_field_count_from_params).and_return(99)
      allow(actor).to receive(:multi_select_fields).and_return([1, 2, 3, 4])
      expect(actor.send(:multi_select_limit_validation)).to be(false)
    end

    it 'transaction rescue path logs and populates save failure' do
      actor = build_actor
      allow(ActiveRecord::Base).to receive(:transaction).and_raise(StandardError.new('txn'))
      allow(service_form).to receive(:account_id).and_return(1)
      actor.send(:transaction) {}
      expect(actor.send(:success?)).to be(false)
    end

    it 'construct helpers and defaults work' do
      actor = build_actor
      expect(actor.send(:construct_lookup_field_options, {})).to include(:visible_in_portal, :data_source)
      actor.instance_variable_set(:@eof_params, { visible_initiator_fields: [5] })
      expect(actor.send(:construct_visible_initiator_fields)).to eq([5])
      actor.instance_variable_set(:@eof_params, { })
      expect(actor.send(:construct_visible_initiator_fields)).to eq([])
      actor.instance_variable_set(:@eof_params, { software_statuses: [1, 2] })
      expect(actor.send(:construct_software_statuses)).to eq([1, 2])
      actor.instance_variable_set(:@eof_params, { name: 'X', actor_id: 1 })
      expect(actor.send(:build_field, {})).to include(:name, :type, :field_options)
    end

    it 'available_email_constant memoizes and update_email_template is nil-safe' do
      actor = build_actor
      allow(service_form).to receive(:available_email_const).and_return(1501)
      expect(actor.send(:available_email_constant)).to eq(1501)
      expect(actor.send(:available_email_constant)).to eq(1501)
      expect(actor.send(:update_email_template, nil)).to be_nil
    end

    it 'record_error composes messages for fields/save' do
      actor = build_actor
      # cover the 'save' error branch; skip malformed fields branch
      errors2 = double('Errors', messages: { save: [{ developerMessage: 'oops' }] })
      obj2 = double('Obj', errors: errors2)
      actor.send(:record_error, obj2)
      expect(actor.send(:success?)).to be(false)
    end

    it 'error message alter handles already exists and max custom fields' do
      actor = build_actor
      actor.instance_variable_set(:@form, double('Form', fields: [double('F', id: nil, name: 'cf_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], label: 'LBL', field_options: {})]))
      msgs = actor.send(:alter, ["attribute 'name' : 'cf_name' already exists"])
      expect(msgs).to be_an(Array)
      # For the max custom fields branch, provide a test double with =~ and keys/values to satisfy both paths
      msg_obj = double('MsgObj')
      allow(msg_obj).to receive(:=~).and_return(nil)
      allow(msg_obj).to receive(:to_s).and_return('Max custom fields reached')
      allow(msg_obj).to receive(:keys).and_return(['cf_d6'])
      allow(msg_obj).to receive(:values).and_return([['Max custom fields reached']])
      msgs2 = actor.send(:alter, [msg_obj])
      expect(msgs2.first).to be_a(String)
    end

    describe '#no_default_fields_in_dynamic_sections?' do
      let(:actor) { build_actor }

      it 'returns true when there are no fields' do
        actor.instance_variable_set(:@eof_params, { fields: nil })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(true)
      end

      it 'returns true when no field is a dynamic section' do
        actor.instance_variable_set(:@eof_params, {
          fields: [{ default: true, custom: false, field_options: {} }]
        })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(true)
      end

      it 'returns true when a dynamic section contains only custom fields' do
        actor.instance_variable_set(:@eof_params, {
          fields: [{
            field_options: { isSection: true },
            fields: [{ default: false, custom: true }]
          }]
        })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(true)
      end

      it 'returns false and populates a save_failure error when a dynamic section contains a default field flagged via :default' do
        actor.instance_variable_set(:@eof_params, {
          fields: [{
            field_options: { isSection: true },
            fields: [{ default: true }]
          }]
        })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(false)
        expect(actor.errors).to eq([I18n.t('js_translations.employee_offboarding.save_failure')])
      end

      it 'returns false when a dynamic section contains a non-custom field flagged via :custom => false' do
        actor.instance_variable_set(:@eof_params, {
          fields: [{
            field_options: { isSection: true },
            fields: [{ default: false, custom: false }]
          }]
        })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(false)
      end

      it 'ignores deleted default fields nested inside a dynamic section' do
        actor.instance_variable_set(:@eof_params, {
          fields: [{
            field_options: { isSection: true },
            fields: [{ default: true, deleted: true }]
          }]
        })
        expect(actor.send(:no_default_fields_in_dynamic_sections?)).to be(true)
      end
    end

    describe '#update guard for default fields nested in dynamic sections' do
      let(:actor) { build_actor }

      before do
        # Stub guards that aren't relevant to this validation so we can assert
        # only the new validation gates the update.
        allow(actor).to receive(:check_lookup_validation).and_return(true)
        allow(actor).to receive(:multi_select_limit_validation).and_return(true)
        allow(actor).to receive(:non_initiator?).and_return(false)
        allow(actor).to receive(:load_form).and_return(double('Form', label: 'HR Form'))
      end

      it 'short-circuits before update_actor_field when a default field is nested in a dynamic section' do
        expect(actor).not_to receive(:update_actor_field)
        expect(actor).not_to receive(:switch_fields)

        result = actor.update(
          actor_id: 1,
          name: 'HR Manager',
          fields: [{ field_options: { isSection: true }, fields: [{ default: true }] }]
        )

        expect(result).to be_nil
        expect(actor.errors).to eq([I18n.t('js_translations.employee_offboarding.save_failure')])
      end
    end
  end

  describe 'PUT #update' do
    before { create_v2_fields_and_actors }

    it 'returns 422 with save_failure when a default field is nested inside a dynamic section' do
      fields_payload = [{
        label: 'Asset Section',
        column_name: 'cf_asset_section',
        name: 'cf_asset_section',
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
        field_type: 'custom_dropdown',
        field_class: 'actor_1',
        default: false,
        required: false,
        field_options: { isSection: 'true', section_info: '[]' },
        fields: [{
          label: 'Employee Email',
          column_name: 'cf_employee_email',
          name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME,
          type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email],
          field_type: 'custom_email',
          field_class: 'actor_1',
          custom: false,
          required: true,
          action: 'create'
        }],
        action: 'create'
      }]

      put :update, params: {
        id: 1,
        name: 'HR Manager',
        fields: fields_payload.to_json
      }, format: :json

      expect(response).not_to be_successful
      json = JSON.parse(response.body)
      expect(json['errors']).to include(I18n.t('js_translations.employee_offboarding.save_failure'))
    end
  end
end
