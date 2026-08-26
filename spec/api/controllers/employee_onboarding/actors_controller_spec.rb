# frozen_string_literal: true
require 'spec_helper'

module EmployeeOnboarding
  RSpec.describe ActorsController, type: :controller, v2_controller: true do
    include JsonPattern
    include OnboardingFormsHelper
    include Catalog::ItemHelper
    include ::Admin::EmployeeOnboardingHelper
    include ::EmployeeOnboardingHelper

    def wrap_cname(params)
      { actor: params }
    end

    def hard_reset_employee_onboarding_form_for_formserv
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
      @onb_form = @account.reload.employee_onboarding_form
      @account.clear_onboarding_actors_from_cache
      delete_all_actors_with_forms
    end

    before do
      setup
    end
    setup :activate_authlogic

    before(:each) do
      @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      allow_any_instance_of(ActorsController).to receive(:check_privilege).and_return(true)
      build_mail
      build_form if @account.employee_onboarding_form.nil?
      OnboardingRequest.where(account_id: @account.id).destroy_all
      @onb_form = @account.employee_onboarding_form
      @time = Time.zone.now
      @account.clear_onboarding_actors_from_cache
    end
    it 'index without migration' do
      delete_all_actors_with_forms
      get(:index, params: controller_params[:params])
      assert_response(200)
      match_json(actors: @onb_form.actors_from_cache(true))
    end
    it 'index with migration' do
      create_actors
      get(:index, params: controller_params[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expect((actual_response.count >= 1)).to be_truthy
      match_json(actors: @onb_form.actors_from_cache(true))
      remove_actors
    end
    it 'actor create without name attribute' do
      post(:create, params: construct_params({})[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json([actual_response['errors'][0]], [bad_request_error_pattern(:name, "This field cannot be empty", code: :missing_field)])
    end
    it 'actor create with long name' do
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 100), email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern('name', :too_long_too_short, current_count: 100, element_type: 'characters', max_count: 50, min_count: 1)])
    end
    it 'actor create with email template error having wrong braces pattern in subject' do
      allow_any_instance_of(EmployeeOnboarding::ActorValidation).to(receive(:initiator?).and_return(false))
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 10), email: ({ subject: 'Test subject {{placeholder}', message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:email_template, I18n.t('js_translations.employee_offboarding.errors.placeholder_error'), code: :invalid_value)])
    end
    it 'actor create with email template error having wrong braces pattern in subject with only {{' do
      allow_any_instance_of(EmployeeOnboarding::ActorValidation).to(receive(:initiator?).and_return(false))
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 10), email: ({ subject: 'Test subject {{', message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:email_template, I18n.t('js_translations.employee_offboarding.errors.placeholder_error'), code: :invalid_value)])
    end
    it 'actor create with email template error having wrong braces pattern in message' do
      allow_any_instance_of(EmployeeOnboarding::ActorValidation).to(receive(:initiator?).and_return(false))
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 10), email: ({ message: 'Test subject {{ abc', subject: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:email_template, I18n.t('js_translations.employee_offboarding.errors.placeholder_error'), code: :invalid_value)])
    end
    it 'actor create with more than three actors' do
      create_actors
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 10), email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:new_actor_id, I18n.t('activerecord.errors.messages.limit_exceeded_active_users'))])
      remove_actors
    end
    it 'actor create limit validation' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(label: 'check1', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id))
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      create_100_actors
      post(:create, params: construct_params(name: Faker::Lorem.characters(number: 49), email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      expected_errors = [
        bad_request_error_pattern(:limit_exceeded, I18n.t('activerecord.errors.messages.limit_exceeded'))
      ]
      match_custom_json(actual_response['errors'], expected_errors)
      remove_actors
    end
    it 'actor create with same name' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(label: 'check1', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id))
      post(:create, params: construct_params(name: 'check1', email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field', name: 'check1', actor_name: @account.onboarding_actors_from_cache.find do |f|
        f[:id].eql?(FormService::EmpOnboardingConstants::INITIATOR)
      end[:name])))
      delete_all_actors_with_forms
      @onb_form.destroy
    end
    it 'actor create with same stakeholder name' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      post(:create, params: construct_params(name: 'HR', email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field', name: 'HR Manager', actor_name: @account.onboarding_actors_from_cache.find do |f|
        f[:id].eql?(FormService::EmpOnboardingConstants::INITIATOR)
      end[:name])))
      delete_all_actors_with_forms
      @onb_form.destroy
    end
    it 'actor create with invalid visible fields' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(label: 'check1', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id))
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      post(:create, params: construct_params(name: 'reporting_manager', visible_initiator_fields: (["#{@onb_form.actor_form.fields.first.id}X"]), email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:visible_initiator_fields, I18n.t('activerecord.errors.messages.visible_fields_not_present')))
      delete_all_actors_with_forms
      @onb_form.destroy
    end
    it 'actor create with existing onboarding request' do
      ActiveRecord::Base.connection.execute('DELETE FROM onboarding_requests;')
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      ActiveRecord::Base.connection.execute("INSERT INTO onboarding_requests (`id`, `account_id`, `status`, `actors_resp_status`, `request_data`, `requester_id`, `ticket_id`) VALUES (2,#{@account.id} , 1, 7,'{}' , 1, null);")
      post(:create, params: construct_params(name: 'reporting_manager', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:progressing_request, I18n.t('activerecord.errors.messages.existing_request_present')))
      delete_all_actors_with_forms
      @onb_form.destroy
      ActiveRecord::Base.connection.execute('DELETE FROM onboarding_requests;')
    end
    it 'actor create with error from formserv' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)

      error_message = double(messages: { fields: [{ status: 400, code: 1015, message: 'Multiple Fields with same attribute cannot be created', link: '', developerMessage: 'attribute \'label\' : \'HR\' already exists' }] })

      allow_any_instance_of(EmployeeOnboardingForm).to receive(:bulk_update_fields).and_return(true)
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:errors).and_return(error_message)

      post(:create, params: construct_params(name: 'HR', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])

      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field')))

      # reset mocks to avoid affecting below methods doing reset of test data
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:bulk_update_fields).and_call_original
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:errors).and_call_original

      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor create with valid conditions' do
      delete_all_actors_with_forms
      field_ids = @onb_form.fields.map { |field| field.id }
      field_ids.each do |field_id|
        @onb_form.delete_field(field_id)
      end
      post(:create, params: construct_params(name: 'HR', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(201)
      match_json(actor: @onb_form.reload.form_data[:actors].first)
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor create with visible fields' do
      delete_all_actors_with_forms
      field_ids = @onb_form.fields.map { |field| field.id }
      field_ids.each do |field_id|
        @onb_form.delete_field(field_id)
      end
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(label: 'check1', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id))
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      post(:create, params: construct_params(name: 'reporting_manager', visible_initiator_fields: (["#{@onb_form.actor_form.fields.first.id}"]), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(201)
      match_json(actor: @onb_form.actor_info(@onb_form.reload.form_data[:actors].last[:id]))
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update without name attribute' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      put(:update, params: construct_params({ id: 1, email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }) }, random_param: '')[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:name, "This field cannot be empty", code: :missing_field)])
      delete_all_actors_with_forms
      @onb_form.reload
      Account.current.reload
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update with long name' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      put(:update, params: construct_params(id: 1, name: Faker::Lorem.characters(number: 51), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('name', :too_long_too_short, current_count: 51, element_type: 'characters', max_count: 50, min_count: 1)])
      delete_all_actors_with_forms
      @onb_form.reload
      Account.current.reload
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update without corresponding actor id' do
      put(:update, params: construct_params(id: 10, name: Faker::Lorem.characters(number: 10), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:actor_id, :invalid_actor)])
    end
    it 'get status 400 for actor update with same name initiator' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      put(:update, params: construct_params(id: 2, name: 'check1', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field')))
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update with invalid visible fields' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      put(:update, params: construct_params(id: 2, name: 'Hey', visible_initiator_fields: (["#{@onb_form.actor_form.fields.first.id}X"]), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:visible_initiator_fields, I18n.t('activerecord.errors.messages.visible_fields_not_present')))
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update with valid visible fields' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      put(:update, params: construct_params(id: 2, name: 'Hey', visible_initiator_fields: (["#{@onb_form.actor_form.fields.first.id}"]), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
      _actual_response = parse_response(response.body)
      match_json(actor: @onb_form.actor_info(@onb_form.reload.form_data[:actors].last[:id]))
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update with valid item visibility' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      put(:update, params: construct_params(id: 2, name: 'Hey', visible_initiator_fields: (["#{@onb_form.actor_form.fields.first.id}"]), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }), items_visible: true)[:params])
      _actual_response = parse_response(response.body)
      match_json(actor: @onb_form.actor_info(@onb_form.reload.form_data[:actors].last[:id]))
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor update with error from formserv' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:save).and_return(false)

      put(:update, params: construct_params(id: 2, name: 'HR', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])

      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'].first, bad_request_error_pattern(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field')))

      # reset mocks to avoid affecting below methods doing reset of test data
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:errors).and_call_original
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:save).and_call_original

      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor initiator delete' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      delete(:destroy, params: construct_params(id: 1)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:actor_id, I18n.t('activerecord.errors.messages.exclusion'))])
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor delete with existing onboarding request' do
      ActiveRecord::Base.connection.execute('DELETE FROM onboarding_requests;')
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      ActiveRecord::Base.connection.execute("INSERT INTO onboarding_requests (`id`, `account_id`, `status`, `actors_resp_status`, `request_data`, `requester_id`, `ticket_id`) VALUES (2,#{@account.id} , 1, 7,'{}' , 1, null);")
      delete(:destroy, params: construct_params(id: 2)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:progressing_request, I18n.t('activerecord.errors.messages.existing_request_present'))])
      ActiveRecord::Base.connection.execute('DELETE FROM onboarding_requests;')
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with custom text' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create' }
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(200)
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    def destroy_and_create_form_hr_rm
      hard_reset_employee_onboarding_form_for_formserv
      create_field_for_onb_form
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
    end
    it 'actor form update with invalid characters label field' do
      begin
        (destroy_and_create_form_hr_rm
         new_fields = [{ label: '#########', column_name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create' }, { label: '@@@@@@@@', column_name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create' }]
         put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(*new_fields).to_json)[:params])
         assert_response(200))
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'actor form update with invalid characters label msf' do
      begin
        (destroy_and_create_form_hr_rm
         field_options = { data_source: LookupFields::Constants::DATA_SOURCES.first[0], link: '/lookup_choices', conditions: '[]' }
         new_field = { label: '@@@@@@@', column_name: 'msf_new1', name: 'msf_new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
         put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
         assert_response(200))
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'actor form update with multi lookup field' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES.first[0], link: '/lookup_choices', conditions: '[]' }
      new_field = { label: ("New-#{@time}"), column_name: 'msf_new1', name: 'msf_new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(200)
      @onb_form = @account.reload.employee_onboarding_form
      expect(true).to be_truthy
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with content field' do
      hard_reset_employee_onboarding_form_for_formserv
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      field_options = { bot_question: '', content_name: ("ContentField-#{@time}"), pdf: 'true', visible_in_agent_portal: 'false', visible_in_portal: 'true', visible_in_public: false }
      new_field = { label: ("ContentField-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], field_type: 'custom_static_rich_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(200)
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with lookup field' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES.first[0], link: '/lookup_choices', conditions: '[]' }
      new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(200)
      @onb_form = @account.reload.employee_onboarding_form
      expect(true).to be_truthy
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with invalid lookup field' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES[2][0], link: '/lookup_choices', conditions: ([{ name: LookupFields::Constants::DATA_SOURCES[2][2].sample, operator: 'inn', value: ("#{@time}") }]) }
      new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(422)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [I18n.t('js_translations.employee_onboarding.lookup_validation_failed')])
      @onb_form = @account.reload.employee_onboarding_form
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with switch fields from custom email to custom lookup big int' do
      hard_reset_employee_onboarding_form_for_formserv
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      actor_2_field = get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, type: :custom_email, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager')
      actor_2_field[:field_options].merge!(internal: 'false')
      @onb_form.create_field(actor_2_field)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      initiator_fields = retrieve_json_fields(@onb_form.actor_form.fields).each { |field| field['field_options']['internal'] = 'true' if field['name'] == 'actor_2' }
      put :update_form, params: construct_params(id: 1, fields: initiator_fields.to_json)[:params]
      assert_response(200)
      @onb_form = @account.reload.employee_onboarding_form
      expect(true).to be_truthy
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update with switch fields from customn lookup big int to custom email' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      field_options = { data_source: LookupFields::Constants::DATA_SOURCES.first[0], link: '/lookup_choices', conditions: '[]', internal: true }
      new_field = { label: 'reporting manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options, parent_id: @onb_form.actor_form.id }
      @onb_form.create_field(new_field)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      initiator_fields = retrieve_json_fields(@onb_form.actor_form.fields).each { |field| field['field_options']['internal'] = 'false' if field['name'] == 'actor_2' }
      put :update_form, params: construct_params(id: 1, fields: initiator_fields.to_json)[:params]
      assert_response(200)
      @onb_form = @account.reload.employee_onboarding_form
      expect(true).to be_truthy
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form update in other actors' do
      hard_reset_employee_onboarding_form_for_formserv
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_class: @onb_form.actor_form.name, action: 'create' }
      put(:update_form, params: construct_params(id: 2, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(200)
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'should not update the form' do
      allow_any_instance_of(ServiceObjects::EmployeeOnboarding::Actor).to receive(:initiator_fields_label_check).and_return(true)
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_class: @onb_form.actor_form.name, action: 'create' }
      put(:update_form, params: construct_params(id: 2, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
      assert_response(422)
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'update from and delete field' do
      begin
        (stub_private_api
         delete_all_actors_with_forms
         create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
         onb_form = @account.employee_onboarding_form
         existing_fields = retrieve_json_fields(onb_form.actor_form.fields)
         existing_fields[0].merge!(action: 'delete')
         put(:update_form, params: construct_params(id: (FormService::EmpOnboardingConstants::INITIATOR), fields: existing_fields.to_json)[:params])
         assert_response(200))
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'update form with dynamic sections' do
      begin
        (stub_private_api
         delete_all_actors_with_forms
         create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
         onb_form = @account.employee_onboarding_form
         new_field = { label: ("New-#{@time}"), column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_class: onb_form.actor_form.name, action: 'create' }
         put(:update_form, params: construct_params(id: (FormService::EmpOnboardingConstants::INITIATOR), fields: retrieve_json_fields(onb_form.actor_form.fields).push(new_field).to_json)[:params])
         assert_response(200))
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'update form with dropdown in dynamic section' do
      begin
        (stub_private_api
         delete_all_actors_with_forms
         create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
         onb_form = @account.employee_onboarding_form
         input_fields = deserialize_lookup_condition(onb_form.actor_form.fields)
         put(:update_form, params: construct_params(id: (FormService::EmpOnboardingConstants::INITIATOR), fields: retrieve_json_fields(input_fields).to_json)[:params])
         assert_response(200))
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'update form with name that is already present in other actor form' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'Employee Name', type: :custom_section, field_class: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.third]
      @onb_form.save(validate: false)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 1 ) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      new_field1 = [{'label': 'Reporting Manager', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}]
      put(:update_form, params: construct_params(id: 2, fields: retrieve_json_fields(new_field1).to_json)[:params])
      assert_response(422)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [I18n.t('js_translations.employee_onboarding.duplicate_field', field_name: 'Reporting Manager', actor: 'Initiator')])
      @onb_form = @account.reload.employee_onboarding_form
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'update form with section field name that is already present in other actor form' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'Employee Name', type: :custom_section, field_class: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.third]
      @onb_form.save(validate: false)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 1 ) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      new_field1 = [{'name': 'cf_dropdown1', 'type': 1003, 'custom': true, 'editable': true, 'position': 1, 'deleted': false, 'required': false, 'visible': true, 'column_type_blob': false, 'nodegroup_skip': false, 'validatable': true, 'builder': true, 'internal': true, 'field_class': 'actor_4', 'id': '58f16cf9-f4ba-41a2-b03a-431e04d48d5c', 'account_id': 1, 'form_id': 7, 'label': 'dropdown1', 'field_options': {'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'visible_in_public': 'false', 'required_for_closure': 'false', 'section_info': '[{\'sectionFields\':[\'hU913OK1h5027pASl60VdcNe9gk5soJp\'],\'sectionChoices\':[]}]', 'isSection': 'true'}, 'derived': false, 'choices': [{'id': '061a6a88-22a8-4207-81b9-e0101cb5cf30', 'value': 'First Choice', 'position': 1, 'editable': false, 'custom': false, 'dependent_ids': {}, 'choice_options': {}, 'field_id': '58f16cf9-f4ba-41a2-b03a-431e04d48d5c'}], 'fields': [{'name': 'cf_check1', 'type': 1001, 'parent_id': '58f16cf9-f4ba-41a2-b03a-431e04d48d5c', 'custom': true, 'editable': true, 'position': 0, 'deleted': false, 'required': false, 'visible': true, 'column_type_blob': false, 'nodegroup_skip': false, 'validatable': true, 'builder': true, 'internal': true, 'field_class': 'actor_4', 'id': 'hU913OK1h5027pASl60VdcNe9gk5soJp', 'account_id': 1, 'form_id': 7, 'label': 'check1', 'field_options': {'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'visible_in_public': 'false', 'required_for_closure': 'false'}, 'derived': false, 'choices': [], 'fields': [], 'regex': {}, 'column_name': 'cf_str10', 'action': 'edit'}], 'regex': {}, 'column_name': 'cf_str11', 'action': 'edit'}, {'label': 'test ddn rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': '', 'isSection': 'true', 'section_info': '[{\'sectionFields\':[\'GEo18cTrESCdlORYsufGHbDx6uPRM8Fw\'],\'sectionChoices\':[]}]'}, 'visible': true, 'required_for_closure': false, 'choices': [{'value': 'First Choice', 'dependent_ids': {}, 'position': 1}], 'action': 'create', 'type': 1003, 'fields': [{'label': 'Reporting Manager ', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'id': 'GEo18cTrESCdlORYsufGHbDx6uPRM8Fw', 'choices': [], 'action': 'edit', 'type': 1001, 'fields': [], 'position': 0}], 'position': 2}]
      put(:update_form, params: construct_params(id: 2, fields: retrieve_json_fields(new_field1).to_json)[:params])
      assert_response(422)
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'should throw error while adding duplicate custom field in same actor form' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'Employee Name', type: :custom_section, field_class: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.third]
      @onb_form.save(validate: false)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 1 ) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      new_field1 = [{'label': 'cf_check1', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}]
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG['formserv_url']}/).to_return(status: 400, body: {'status':400, 'code':1015, 'message':'Multiple Fields with same attribute cannot be created', 'link':'', 'developerMessage':"attribute 'name' : 'cf_check1' already exists"}.to_json) if EnvHelper.mock_formserv?
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      assert_response(422)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: 'cf_check1')])
      @onb_form = @account.reload.employee_onboarding_form
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'When calling the construct_error_field_label it should construct error label for content field with content_name' do
      field = double('field', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], field_options: { 'content_name' => 'Content' })
      allow(@form).to receive(:fields).and_return([field])
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      actor.send(:construct_error_field_label, field.name)
      assert_response(200)
    end
    it 'When calling the initiator_fields_label_check without fields it should return false' do
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, nil, 'Reporting Manager')
      expect(result).to eq(false)
    end
    it 'When calling the initiator_fields_label_check with same field label it should return true' do
      field = {'label': 'Reporting Manager', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, [field], 'Reporting Manager')
      expect(result).to eq(true)
    end
    it 'When calling the initiator_fields_label_check with same field label of dynamic section field it should return true' do
      field = {'label': 'RM', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': '', 'isSection': 'true'}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [{'label': 'Reporting Manager', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}], 'position': 1}
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, [field], 'Reporting Manager')
      expect(result).to eq(true)
    end
    it 'When calling the initiator_fields_label_check with same field label of dynamic section field it should return false' do
      field = {'label': 'RM', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [{'label': 'Reporting Manager', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}], 'position': 1}
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, [field], 'Reporting Manager')
      expect(result).to eq(false)
    end
    it 'When calling the initiator_fields_label_check with same field label of dynamic section field it should return true' do
      field = {'label': 'RM', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': '', 'dependent': 'true'}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [{'label': 'Reporting Manager', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}], 'position': 1}
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, [field], 'Reporting Manager')
      expect(result).to eq(true)
    end
    it 'When calling the initiator_fields_label_check with same field label of dynamic section field it should return false' do
      field = {'label': 'RM', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [{'label': 'Reporting Manager', 'name': 'cf_rm', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1001, 'fields': [], 'position': 1}], 'position': 1}
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      result = actor.send(:initiator_fields_label_check, [field], 'Reporting Manager')
      expect(result).to eq(false)
    end
    it 'When calling the construct_error_field_label it should construct error label for custom dropdown' do
      field = double('field', label: 'Content', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
      allow(@form).to receive(:fields).and_return([field])
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      actor.send(:construct_error_field_label, field.name)
      assert_response(200)
    end
    it 'When calling the construct_error_field_label it should not construct error for no fields' do
      field = double('field', label: 'Content', id: nil, name: 'Content', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
      allow(@form).to receive(:fields).and_return([field])
      actor_id = 1
      params = { actor_id: actor_id }
      actor = ServiceObjects::EmployeeOnboarding::Actor.new(params: params)
      actor.send(:construct_error_field_label, field)
      assert_response(200)
    end
    it 'should throw error while adding duplicate content custom field in same actor form' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'Employee Name', type: :custom_section, field_class: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.third]
      @onb_form.save(validate: false)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 1 ) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      new_field1 = [{'label': 'cf_check1', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': 'content_field', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1024, 'fields': [], 'position': 1}]
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG['formserv_url']}/).to_return(status: 400, body: {'status':400, 'code':1015, 'message':'Multiple Fields with same attribute cannot be created', 'link':'', 'developerMessage':"attribute 'name' : 'content_field' already exists"}.to_json) if EnvHelper.mock_formserv?
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      assert_response(422)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: 'content_field')])
      @onb_form = @account.reload.employee_onboarding_form
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'should throw error while adding duplicate custom dropdown field in same actor form' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'Employee Name', type: :custom_section, field_class: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.third]
      @onb_form.save(validate: false)
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 1 ) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      new_field1 = [{'label': 'cf_check1', 'custom': true, 'placeholder': '', 'required': false, 'field_options': {'visible_in_portal': 'true', 'content_name': '', 'pdf': 'true', 'visible_in_public': false, 'required_for_create': 'false', 'required_for_closure': 'false', 'bot_question': ''}, 'visible': true, 'required_for_closure': false, 'choices': [], 'action': 'create', 'type': 1003, 'fields': [], 'position': 1}]
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG['formserv_url']}/).to_return(status: 400, body: {'status':400, 'code':1015, 'message':'Multiple Fields with same attribute cannot be created', 'link':'', 'developerMessage':"attribute 'name' : 'cf_check1' already exists"}.to_json) if EnvHelper.mock_formserv?
      put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(new_field1).to_json)[:params])
      assert_response(422)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: 'cf_check1')])
      @onb_form = @account.reload.employee_onboarding_form
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'actor form with show' do
      stub_private_api
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      get(:show_form, params: construct_params(id: 1)[:params])
      assert_response(200)
      actual_response = parse_response(response.body)
      expect((actual_response.count > 0)).to be_truthy
      remove_actors
      @onb_form.destroy
      create_onboarding_form
    end
    it 'show form with dynamic sections' do
      begin
        stub_private_api
        delete_all_actors_with_forms
        create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
        get(:show_form, params: construct_params(id: 1)[:params])
        assert_response(200)
        actual_response = parse_response(response.body)
        actual_fields = actual_response['fields'].map { |field| field['name'] }.sort
        expected_fields = @account.employee_onboarding_form.actor_form.active_fields.map(&:name).sort
        expect(expected_fields).to match_array(actual_fields)
      ensure
        (remove_actors
         @onb_form.destroy
         create_onboarding_form)
      end
    end
    it 'actor update changing hr field on changing name' do
      delete_all_actors_with_forms
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
      @onb_form.reload
      @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
      @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
      @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
      @onb_form.reload
      (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
      @onb_form.save(validate: false)
      @onb_form.sync_to_db
      @onb_form.save(validate: false)
      @onb_form.reload
      OnboardingRequest.where(account_id: @account.id).destroy_all
      put(:update, params: construct_params(id: 2, name: 'Hiring Manager', email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
      assert_response(201)
      expect(Account.current.employee_onboarding_form.actor_form.active_fields.detect { |field| field.name.eql?('actor_2') }.label == 'Hiring Manager').to be_truthy
    end
    it 'esm actor create with valid conditions' do
      mock_methods = [[:esm_enhanced_eob?, true], [:non_initiator?, true]]
      stub_eob_actor_instance(mock_methods)
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
      @onb_form = @account.reload.employee_onboarding_form
      @account.clear_onboarding_actors_from_cache
      delete_all_actors_with_forms
      params = { name: 'IT', email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20), from_email: Account.current.from_emails.first[0] }) }
      post(:create, params: construct_params(params)[:params])
      assert_response(201)
      reset_onb_form

    end
    it 'actor update with valid conditions' do
      mock_methods = [[:esm_enhanced_eob?, true], [:non_initiator?, true], [:load_email_template_by_actor_id, Account.current.email_notifications.find_by(notification_type: (Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X))]]
      stub_eob_actor_instance(mock_methods)
      delete_all_actors_with_forms
      create_field_for_onb_form
      params = { id: 1, name: Faker::Lorem.characters(number: 10), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20), from_email: Account.current.from_emails.first[0] }) }
      put(:update, params: construct_params(params)[:params])
      assert_response(201)
      reset_onb_form
    end
    it 'actor update without from email' do
      mock_methods = [[:esm_enhanced_eob?, true], [:non_initiator?, true], [:load_email_template_by_actor_id, Account.current.email_notifications.find_by(notification_type: (Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X))]]
      stub_eob_actor_instance(mock_methods)
      delete_all_actors_with_forms
      create_field_for_onb_form
      params = { id: 1, name: Faker::Lorem.characters(number: 10), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }) }
      put(:update, params: construct_params(params)[:params])
      assert_response(201)
      reset_onb_form
    end

    context ' # refine - ' do
      before(:each) do
        setup
        @account.make_current
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        @account.employee_onboarding_form.destroy
        @account.reload
        build_mail
        build_form
        OnboardingRequest.where(account_id: @account.id).destroy_all
        @onb_form = @account.employee_onboarding_form.reload
        @time = Time.zone.now
      end

      it 'actor update without corresponding actor form' do
        delete_all_actors_with_forms
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        put(:update, params: construct_params(id: 1, name: Faker::Lorem.characters(number: 10), email: ({ subject: Faker::Lorem.characters(number: 20), message: Faker::Lorem.characters(number: 20) }))[:params])
        assert_response(400)
        actual_response = parse_response(response.body)
        match_custom_json(actual_response['errors'], [bad_request_error_pattern(:form_not_present, I18n.t('activerecord.errors.messages.form_not_present'))])
        remove_actors
      end

      it 'actor delete without corresponding actor form' do
        delete_all_actors_with_forms
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        delete(:destroy, params: construct_params(id: 1)[:params])
        assert_response(400)
        actual_response = parse_response(response.body)
        match_custom_json(actual_response['errors'], [bad_request_error_pattern(:form_not_present, I18n.t('activerecord.errors.messages.form_not_present'))])
        remove_actors
      end

      it 'actor delete with invalid actor' do
        remove_actors
        delete(:destroy, params: construct_params(id: 1)[:params])
        assert_response(400)
        actual_response = parse_response(response.body)
        match_custom_json(actual_response['errors'], [bad_request_error_pattern(:actor_id, :invalid_actor)])
      end

      it 'actor delete' do
        delete_all_actors_with_forms
        @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
        @onb_form.reload
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
        @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
        @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
        @onb_form.reload
        (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
        @onb_form.save(validate: false)
        @onb_form.sync_to_db
        @onb_form.save(validate: false)
        delete(:destroy, params: construct_params(id: 2)[:params])
        assert_response(204)
        @onb_form = @account.reload.employee_onboarding_form
        expect(@onb_form.find_field_by(:name, 'actor_2')).to(be_nil)
        expect(@onb_form.actor_form(2)).to(be_nil)
        remove_actors
      end

      it 'content field sanitization' do
        delete_all_actors_with_forms
        @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
        @onb_form.reload
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        @onb_form.sync_to_db
        field_options = { bot_question: '', content_name: ("ContentField-#{@time}"), pdf: 'true', visible_in_agent_portal: 'false', visible_in_portal: 'true', visible_in_public: false }
        new_field = { label: "<div><h1>Header 1</h1><script>alert(document.cookie)</script><p>Test Content <u>List</u> <ul><li>item1</li> <li>item2</li></ul> </p><img src=''>", column_name: 'new1', name: 'new1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], field_type: 'custom_static_rich_text', field_class: @onb_form.actor_form.name, action: 'create', field_options: field_options }
        put(:update_form, params: construct_params(id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(new_field).to_json)[:params])
        assert_response(200)
        @onb_form.reload
        id = "cf_contentfield-#{@time}".parameterize('_')
        field = Account.current.employee_onboarding_form.reload.actor_form.active_fields.detect do |field|
          (field.name == id)
        end
        expect(field.label.html_safe?).to be true
        expect(CGI.unescapeHTML(field.field_options['content_name'])).to(eq("ContentField-#{@time}"))
        remove_actors
      end

      it 'dropdown field sanitization' do
        delete_all_actors_with_forms
        @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
        @onb_form.reload
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        @onb_form.sync_to_db
        dropdown_field = { label: 'Dropdown 121', column_name: 'new1', name: 'cf_dropdown_121', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: @onb_form.actor_form.name,
          action: 'create', choices: [
            { "id": 2, "value": 'Senior &amp; Manager', "position":1}
          ]
        }
        dynamic_section = build_dynamic_section_data
        dynamic_section[:field_options][:isSection] = 'true'
        dynamic_section[:fields].push(dropdown_field)
        put :update_form, params: request_params.merge!({ id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push(dropdown_field, dynamic_section).to_json })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        dd_field = Account.current.employee_onboarding_form.reload.actor_form.active_fields.detect { |f| f.name == 'cf_dropdown_121' }
        dynamic_field = Account.current.employee_onboarding_form.reload.actor_form.active_fields.detect { |f| f.type == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] && f.fields.present? }
        expect(dd_field.choices.detect { |c| c.id == '2' }.value).to eq('Senior & Manager')
        expect(dynamic_field.fields.last.choices.detect { |c| c.id == '2' }.value).to eq('Senior & Manager')
      end

      it 'actor update not changing hr field on not changing name' do
        delete_all_actors_with_forms
        @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
        @onb_form.reload
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        @onb_form.create_field(get_field_template_eob(field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'check1'))
        @onb_form.create_field(get_field_template_eob(label: 'Reporting Manager', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_2'))
        @onb_form.create_field(get_field_template_eob(name: 'actor_2', field_class: @onb_form.actor_form.name, parent_form_id: @onb_form.actor_form.id, label: 'Reporting Manager'))
        @onb_form.reload
        (@onb_form.form_data[:actors] << actor_json.find { |actor| (actor[:id] == 2) })
        @onb_form.save(validate: false)
        @onb_form.sync_to_db
        @onb_form.save(validate: false)
        @onb_form.reload
        OnboardingRequest.where(account_id: @account.id).destroy_all
        put(:update, params: construct_params(id: 2, name: 'Reporting Manager', email: ({ subject: Faker::Lorem.characters(number: 120), message: Faker::Lorem.characters(number: 120) }))[:params])
        assert_response(201)
        expect(Account.current.employee_onboarding_form.actor_form.active_fields.detect { |field| field.name.eql?('actor_2') }.label == 'Reporting Manager').to be_truthy
      end
    end

    it 'should not update actor with max content field limit in params' do
      delete_all_actors_with_forms
      create_field_for_onb_form
      arr = []
      22.times do
        arr << build_content_field
      end
      put :update_form, params: request_params.merge!({ id: 1, fields: arr.to_json})
      expect(response).to have_http_status(422)
    end

    context 'sanitization' do
      before(:each) do
        setup
      end

      it 'throws error if dropdown choices are empty' do
        delete_all_actors_with_forms
        @onb_form.create_field get_field_template_eob({ label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1' })
        @onb_form.reload
        @onb_form.form_data[:actors] = [actor_json.first]
        @onb_form.save(validate: false)
        @onb_form.reload
        @onb_form.sync_to_db
        put :update_form, params: request_params.merge!({ id: 1, fields: retrieve_json_fields(@onb_form.actor_form.fields).push({}).to_json })
        expect(response).to have_http_status(422)
        @onb_form.destroy
        create_onboarding_form
      end
    end
    def stub_eob_actor_instance(methods)
      methods.each do |method|
        allow_any_instance_of(ServiceObjects::EmployeeOnboarding::Actor).to receive(method[0]).and_return(method[1])
      end
    end
    def create_field_for_onb_form
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
      @onb_form.form_data[:actors] = [actor_json.first]
      @onb_form.save(validate: false)
    end
    def reset_onb_form
      delete_all_actors_with_forms
      @onb_form.destroy
      create_onboarding_form
      @onb_form = @account.reload.employee_onboarding_form
    end

  end
end
