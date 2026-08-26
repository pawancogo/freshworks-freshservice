# frozen_string_literal: true

require 'spec_helper'
migration_file_name = Dir[Rails.root.join('db/migrate/*_add_actors_to_onboarding_form.rb')].first
require migration_file_name
describe Public::OnboardingController do
  include EmployeeOnboardingHelper
  include Itil::PlaceHoldersHelper
  include Catalog::ItemHelper
  include TicketHelper
  include SupportOnboardingFormservMethods

  setup :activate_authlogic

  before_all do
    Account.fetch_by_id(@account.id).make_current
    @user = create_dummy_customer
  end
  describe 'when feature is enabled' do
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
      @actor_id = @initiator_id
      @initiator_form_name = "actor_#{@initiator_id}"
      @rm_id = FormService::EmpOnboardingConstants::ACTORS_BY_TOKEN[:reporting_manager]
      @rm_form_name = "actor_#{@rm_id}"
      if @account.employee_onboarding_form.nil? # Can be removed post GA
        build_onboarding_form_v2
      else
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        create_onboarding_lookup_field
      end
      @account.employee_onboarding_form.update_active(true)
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      @tmp_name = 'Test Template'
      @parent_template = ob_parent_template || create_onboarding_template({ name: @tmp_name }, true)
      @template = create_onboarding_template({ name: 'Child Template' })
      create_onboarding_request(form_data.to_json)
    end

    before(:each) do
      @account.reload
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    end

    it 'other stakeholders should see the initiator filled data in their form' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
      get :get_details, params: params
      assigns(:initiator_hash).should_not be_nil
    end

    it 'when ticket has a subject it returns the ticket subject' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      ob_req.ticket_id = create_ticket(requester_id: @user.id).id
      ob_req.save!
      expect(ob_req.request_title).to be_present
    end

    it 'when ticket is not present returns parent template subject' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      expect(ob_req.request_title(@parent_template.name)).to be_present
    end

    it 'other stakeholders should not see the item details if visibility is turned off' do
      actor_id = 2
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      ob_form.form_data[:actors].detect { |actor| actor[:id] == actor_id }[:items_visible] = false
      ob_form.save(validate: false)
      account.clear_onboarding_actors_from_cache

      form = ob_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, actor_id], Helpdesk::SECRET_2) }
      get :get_details, params: params
      assigns(:initiator_hash)[:item_data].should eql []
    end

    it 'other stakeholders should see the initiator filled data in their form with lookup field and dependent field' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      create_onboarding_lookup_field unless lookup_field_check_in_form?
      existing_field_names = load_actor_form.fields.collect(&:name)
      formserv_create_field(existing_field_names, [get_field_eob({ type: :nested_field })])
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
      get :get_details, params: params
      assigns(:initiator_hash).should_not be_nil
    end

    it 'onboarding placeholders' do
      result = onboarding_placeholders
      assert_equal result[:onboarding_request]['Initiator'][4][4][:nested], [['{{ticket.onboarding_request.actor_1.date_of_joining_iso}}', 'Date of joining ISO', '', 'date_of_joining_iso']]
      assert_equal result[:onboarding_request]['Initiator'][3][4][:nested].first, ["{{ticket.onboarding_request.actor_1.actor_2_id}}", "Reporting Manager ID", "", "actor_2_id"]
      assert_equal result[:onboarding_request]['Initiator'][3][4][:nested].last, ["{{ticket.onboarding_request.actor_1.actor_2_email}}", "Reporting Manager Email", "", "actor_2_email"]
    end

    it 'other stakeholders should see the initiator filled data in their form with url field' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      existing_field_names = load_actor_form.fields.collect(&:name)
      formserv_create_field(existing_field_names,
                            [get_field_eob({ type: :custom_url, field_class: load_actor_form.name, parent_form_id: load_actor_form.id,
                                             required: false })])
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
      get :get_details, params: params
      assigns(:initiator_hash).should_not be_nil
    end

     it 'date placeholders with %Y-%m-%d (japan) datetime format' do
      account_additional_settings = Account.current.account_additional_settings
      account_additional_settings.date_format = 3
      Account.current.account_additional_settings.save!
      Account.current.clear_account_additional_settings_from_cache
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      field = field_data.select { |a| a['name'].eql?('doj') }&.first
      iso_value = ob_req.convert_date_to_iso(field)
      place_holders = ob_req.placeholders_hash
      expect(place_holders.key?('doj_iso')).to be false
      expect(place_holders['date_of_joining_iso']).to eq(iso_value)
    end

    it 'date placeholders with %m-%d-%Y (us) datetime format' do
      account_additional_settings = Account.current.account_additional_settings
      account_additional_settings.date_format = 2
      Account.current.account_additional_settings.save!
      Account.current.clear_account_additional_settings_from_cache
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      field = field_data.select { |a| a['name'].eql?('doj') }&.first
      iso_value = ob_req.convert_date_to_iso(field)
      place_holders = ob_req.placeholders_hash
      expect(place_holders.key?('doj_iso')).to be false
      expect(place_holders['date_of_joining_iso']).to eq(iso_value)
    end

     it 'placeholders with %d-%m-%Y (non-us) datetime format' do
      account_additional_settings = Account.current.account_additional_settings
      account_additional_settings.date_format = 1
      Account.current.account_additional_settings.save!
      Account.current.clear_account_additional_settings_from_cache
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      field = field_data.select { |a| a['name'].eql?('doj') }&.first
      iso_value = ob_req.convert_date_to_iso(field)
      place_holders = ob_req.placeholders_hash
      expect(place_holders.key?('doj_iso')).to be false
      expect(place_holders['date_of_joining_iso']).to eq(iso_value)
    end

    it 'lookup placeholders with id and email resolution' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      place_holders = ob_req.placeholders_hash
      user_field = field_data.select { |field| field['type'].eql?(501) && field['datasource'].eql?(5) }&.first
      multi_user_field = field_data.select { |field| field['type'].eql?(502) && field['datasource'].eql?(5) }&.first
      user_field_value = user_field['value']&.to_i
      multi_user_field_value = multi_user_field['value'].map(&:to_i)
      user_field_name = Account.current.all_users.where(id: user_field_value).first.deactivated_name
      user_field_email = Account.current.all_users.where(id: user_field_value).first.email
      multi_user_field_email = Account.current.all_users.where(id: multi_user_field_value)&.pluck(:email)&.join(', ')
      expect(place_holders["#{user_field['name']}"]).to eq(user_field_name)
      expect(place_holders["#{user_field['name']}_id"]).to eq(user_field_value)
      expect(place_holders["#{user_field['name']}_email"]).to eq(user_field_email)
      expect(place_holders["#{multi_user_field['name']}_id"]).to eq(multi_user_field_value&.join(', '))
      expect(place_holders["#{multi_user_field['name']}_email"]).to eq(multi_user_field_email)
    end

    it 'public url should render the employee/manager form' do
      ob_req = OnboardingRequest.last
      token = JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2)
      params = { token: token }
      get :get_details, params: params
      expect(response).to be_successful
    end

    it 'render form_message when link validity is cancelled' do
      ob_req = OnboardingRequest.last
      allow_any_instance_of(OnboardingRequest).to receive(:cancelled?).and_return(true)
      token = JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2)
      params = { token: token }
      get :get_details, params: params
      expect(response).to be_successful
    end

    it 'render 404 when decoded payload is not present' do
      params = { token: '' }
      get :get_details, params: params
      assert_response(404)
    end

    it 'schedule reminder must be called if employee/manager update an onboarding request' do
      build_mail
      ob_req = OnboardingRequest.last
      form = @account.employee_onboarding_form.find_field_by(:name, @rm_form_name)
      form_data = construct_form_data(form.fields)
      rem_count_before_eob_request = Sidekiq::Queues.jobs_by_queue['schedule'].count
      post :submit_response, params: { token: ob_req.jwtutil_generate_jwt_token([ob_req.id, 2]), actor_data_attributes: form_data.to_json }
      rem_count_after_eob_request = Sidekiq::Queues.jobs_by_queue['schedule'].count
      expect(rem_count_after_eob_request).to be_eql(rem_count_before_eob_request + 1)
    end

    it 'employee/manager should be allowed to update an onboarding request' do
      ob_req = OnboardingRequest.last
      form = @account.employee_onboarding_form.find_field_by(:name, @rm_form_name)
      form_data = construct_form_data(form.fields)
      post :submit_response, params: { token: ob_req.jwtutil_generate_jwt_token([ob_req.id, 2]), actor_data_attributes: form_data.to_json }
    end

    it 'employee/manager should be allowed to view an updated onboarding request when delegation flag is enabled' do
      ob_req = OnboardingRequest.last
      form = @account.employee_onboarding_form.find_field_by(:name, @rm_form_name)
      form_data = construct_form_data(form.fields)
      post :submit_response, params: { token: ob_req.jwtutil_generate_jwt_token([ob_req.id, 2]), actor_data_attributes: form_data.to_json }
      params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
      expect(controller).not_to receive(:redirect_for_inactive_actor)
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form'
    end

    it 'employee/manager should be allowed to view an updated onboarding request when delegation flag is enabled with inactive_actor and return' do
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, @account.employee_onboarding_form.active_actor_ids.max + 1], Helpdesk::SECRET_2) }
      expect(controller).to receive(:redirect_for_inactive_actor).and_call_original
      expect(controller).to receive(:render_with).with('form_message').and_call_original
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'employee/manager should be allowed to view an updated onboarding request when delegation flag is enabled with inactive_actor and return - when form is filled' do
      ob_req = OnboardingRequest.last
      allow_any_instance_of(OnboardingRequest).to receive(:form_filled?).and_return(true)
      params = { token: JWT.encode([ob_req.id, @account.employee_onboarding_form.active_actor_ids.max + 1], Helpdesk::SECRET_2) }
      expect(controller).to receive(:redirect_for_inactive_actor).and_call_original
      expect(controller).to receive(:render_with).with('form_message', 'success').and_call_original
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'employee/manager should be allowed to view an updated onboarding request when delegation flag is enabled and successfully form filled inactive actor' do
      ob_req = OnboardingRequest.last
      params = { token: JWT.encode([ob_req.id, @account.employee_onboarding_form.active_actor_ids.max + 1], Helpdesk::SECRET_2) }
      expect(controller).to receive(:redirect_for_inactive_actor).and_call_original
      allow_any_instance_of(OnboardingRequest).to receive(:form_filled?).and_return(true)
      expect(controller).to receive(:render_with).with('form_message', 'success').and_call_original
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'employee/manager should not be allowed to view an updated onboarding request when delegation flag is enabled but delegatee was not set' do
      ob_req = OnboardingRequest.last
      form = @account.employee_onboarding_form.find_field_by(:name, @rm_form_name)
      form_data = construct_form_data(form.fields)
      post :submit_response, params: { token: ob_req.jwtutil_generate_jwt_token([ob_req.id, 2]), actor_data_attributes: form_data.to_json }
      params = { token: JWT.encode([ob_req.id, 2, @user.id], Helpdesk::SECRET_2) }
      get :get_details, params: params
      response.should render_template(partial: 'public/approvals/_token_expired')
    end

    it 'should submit response when onboarding request form is filled' do
      ob_req = OnboardingRequest.last
      form = @account.employee_onboarding_form.find_field_by(:name, @rm_form_name)
      form_data = construct_form_data(form.fields)
      allow_any_instance_of(OnboardingRequest).to receive(:form_filled?).and_return(true)
      post :submit_response, params: { token: ob_req.jwtutil_generate_jwt_token([ob_req.id, 2]), actor_data_attributes: form_data.to_json }
      expect(response).to be_successful
    end

  end

  describe 'Onboarding Build Kits - Show Quantity' do
    before_all do
      @account.make_current
      @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
      @actor_id = @initiator_id
      @rm_id = FormService::EmpOnboardingConstants::ACTORS_BY_TOKEN[:reporting_manager]
      if @account.employee_onboarding_form.nil? # Can be removed post GA
        build_onboarding_form_v2
      else
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        create_onboarding_lookup_field
      end
      @account.employee_onboarding_form.update_active(true)
      @eob_form = @account.employee_onboarding_form.actor_form
      @category = create_service_category
    end

    before(:each) do
      allow(controller).to receive(:require_feature).and_return(true)
      allow(controller).to receive(:check_link_validity).and_return(true)
      @account.enable_support_v2
    end

    context 'when item has enabled quantity' do

      let(:item_with_quantity) { create_service_item_with_all_dynamic_section_fields(@category.id, {quantity_visibility: true}) }

      it 'other stakeholders should see the additional data and quantity' do
        form_data = construct_form_data(@eob_form.fields, [item_with_quantity.id])
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1019) }.first
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_with_quantity.id , required: false}], actor_id: @rm_id})
        create_onboarding_request(form_data.to_json)
        ob_req = OnboardingRequest.last
        params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
        get :get_details, params: params
        quantity_add_data = assigns(:initiator_hash)[:item_data].each { |item| return false unless item.key?(:quantity) && item.key?(:additional_data) }
        expect(quantity_add_data).not_to be false
      end

      it 'other stakeholders should see the additional data and quantity - when form is filled' do
        actor_id = 2
        ob_form = @account.employee_onboarding_form
        ob_form.form_data[:actors].detect { |actor| actor[:id] == actor_id }[:items_visible] = true
        ob_form.save(validate: false)
        account.clear_onboarding_actors_from_cache

        form = ob_form.actor_form
        form_data = construct_form_data(form.fields, [item_with_quantity.id])
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1019) }.first
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_with_quantity.id , required: false}], actor_id: @rm_id})
        create_onboarding_request(form_data.to_json)
        ob_req = OnboardingRequest.last
        initiator_data = ob_req.initiator_data
        allow_any_instance_of(OnboardingRequest).to receive(:filled_actor_data).and_return(initiator_data)
        params = { token: JWT.encode([ob_req.id, actor_id], Helpdesk::SECRET_2) }
        allow_any_instance_of(OnboardingRequest).to receive(:form_filled?).and_return(true)
        get :get_details, params: params
        quantity_add_data = assigns(:initiator_hash)[:item_data].each { |item| return false unless item.key?(:quantity) && item.key?(:additional_data) }
        expect(quantity_add_data).not_to be false
      end
    end

    context 'when item has disabled quantity' do

      let(:item_without_quantity) { create_service_item_with_all_dynamic_section_fields(@category.id, {quantity_visibility: false}) }

      it 'request should have additional data' do
        form_data = construct_form_data(@eob_form.fields, [item_without_quantity.id])
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1019) }.first
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_without_quantity.id , required: false}], actor_id: @rm_id})
        create_onboarding_request(form_data.to_json)
        ob_req = @account.employee_onboardings.last
        params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
        get :get_details, params: params
        quantity_add_data = assigns(:initiator_hash)[:item_data].each { |item| return false if item.key?(:additional_data) && !item.key?(:quantity) }
        expect(quantity_add_data).not_to be false
      end

      it 'request should have additional data and quantity without support v2' do
        form_data = construct_form_data(@eob_form.fields, [item_without_quantity.id])
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1019) }.first
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_without_quantity.id , required: false}], actor_id: @rm_id})
        create_onboarding_request(form_data.to_json)
        ob_req = @account.employee_onboardings.last
        params = { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
        get :get_details, params: params
        quantity_add_data = assigns(:initiator_hash)[:item_data].each { |item| return false if item.key?(:quantity) && item.key?(:additional_data) }
        expect(quantity_add_data).not_to be false
      end
    end
  end

  describe 'when feature is disabled' do
    before(:each) do
      @account.features.employee_onboarding.destroy
    end

    it 'public url should not render employee/manager form' do
      ob_form = @account.employee_onboarding_form
      form = ob_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      token = JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2)
      params = { token: token }
      expect { get :get_details, params: params }.to raise_error
    end
  end

  describe 'with dynamic section' do
    before_all do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
    end

    it 'should show configured visible section field in stakeholder form' do
      allow(controller).to receive(:require_feature).and_return(true)
      allow(controller).to receive(:check_link_validity).and_return(true)
      allow(controller).to receive(:visible_fields).and_return([])
      form_data = construct_form_data(@account.employee_onboarding_form.actor_form.fields)
      _section_field = @account.employee_onboarding_form.actor_form.fields.select(&:has_section?).first
      ob_req = create_onboarding_request(form_data.to_json)
      get :get_details, params: { token: JWT.encode([ob_req.id, 2], Helpdesk::SECRET_2) }
    end

    it 'date placeholders with %m-%d-%y datetime format inside dynamic section' do
      account_additional_settings = Account.current.account_additional_settings
      account_additional_settings.date_format = 1
      Account.current.account_additional_settings.save!
      Account.current.clear_account_additional_settings_from_cache
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
      @actor_id = @initiator_id
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      field = field_data.select { |a| a['options_meta'].present? }&.first
      sub_field = field['options_meta']&.select { |a| a['type'].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) }&.first
      iso_value = ob_req.convert_date_to_iso(sub_field)
      place_holders = ob_req.placeholders_hash
      sub_field_iso_name = sub_field['name'] + '_iso'
      expect(place_holders[sub_field_iso_name]).to eq(iso_value)
    end

    it 'without date placeholders with %m-%d-%y datetime format inside dynamic section' do
      account_additional_settings = Account.current.account_additional_settings
      account_additional_settings.date_format = 1
      Account.current.account_additional_settings.save!
      Account.current.clear_account_additional_settings_from_cache
      allow(controller).to receive(:check_link_validity).and_return(true)
      ob_form = @account.employee_onboarding_form
      @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
      @actor_id = @initiator_id
      form = ob_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      form_data["field_data"].select { |a| a[:options_meta].present? }&.first[:options_meta].reject! { |a| a[:type].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) }
      create_onboarding_request(form_data.to_json)
      ob_req = OnboardingRequest.last
      field_data = ob_req.filled_actor_data(@actor_id).field_data
      field = field_data.select { |a| a['options_meta'].present? }&.first
      sub_field = field['options_meta']&.select { |a| a['type'].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) }&.first
      expect(sub_field).to be_nil
      place_holders = ob_req.placeholders_hash
      expect(place_holders[field['name']]).to eq(field['value'])
    end

    describe 'for esm cases' do

      before_all do
        update_onboarding_emails('create')
      end

      after(:all) do
        update_onboarding_emails
      end

      it 'should create eob' do
        actors_info = {1 => {email: "grover.bahringer@hirthe.name", name: "Foo1"}, 2 => {email: "grover.bahringer@hirthe.name", name: ""}, 3 => {email: "grover.bahringer@hirthe.name", name: ""}}
        allow_any_instance_of(OnboardingRequest).to receive(:get_actors_info).and_return(actors_info)
        allow_any_instance_of(Itil::EmailNotification).to receive(:options).and_return({reminder: 1, from_email: Account.current.reply_emails.first[0]})
        form_data = construct_form_data(@account.employee_onboarding_form.actor_form.fields)
        create_onboarding_template({})

        ob_req = create_onboarding_request(form_data.to_json)

        expect(ob_req.is_a?(OnboardingRequest)).to eq(true)
        allow_any_instance_of(Itil::EmailNotification).to receive(:options).and_return({reminder: 1})

        ob_req = create_onboarding_request(form_data.to_json)

        expect(ob_req.is_a?(OnboardingRequest)).to eq(true)
      end

      it 'should create eob with options data' do
        actors_info = {1 => {email: "grover.bahringer@hirthe.name", name: "Foo1"}, 2 => {email: "grover.bahringer@hirthe.name", name: ""}, 3 => {email: "grover.bahringer@hirthe.name", name: ""}}
        allow_any_instance_of(OnboardingRequest).to receive(:get_actors_info).and_return(actors_info)
        form_data = construct_form_data(@account.employee_onboarding_form.actor_form.fields)
        create_onboarding_template({})

        ob_req = create_onboarding_request(form_data.to_json)

        expect(ob_req.is_a?(OnboardingRequest)).to eq(true)
      end
    end
  end

  describe 'render business rule error' do
    it('render business rule error') do
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      @controller.instance_variable_set(:@_action_name, 'submit_response')
      @controller.instance_variable_set(:@br_err_msg, 'business rule validation error')
      @controller.instance_variable_set(:@onboarding_request, @account.employee_onboardings.last)
      allow_any_instance_of(described_class).to receive(:render_with).and_return(true)
      @controller.send(:render_business_rule_error)
      @controller.response.status.should eql(200)
    end

    it('render business rule error without action') do
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      @controller.instance_variable_set(:@_action_name, '')
      @controller.instance_variable_set(:@br_err_msg, 'business rule validation error')
      @controller.instance_variable_set(:@onboarding_request, @account.employee_onboardings.last)
      @controller.send(:render_business_rule_error)
      @controller.response.status.should eql(200)
    end
  end

  describe 'run br validation' do
    it('run br validation without requested_item_values') do
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      @controller.instance_variable_set(:@_business_rules_params, {})
      @controller.send(:run_br_validation)
      @controller.response.status.should eql(200)
    end

    it('run br validation') do
      response = ActionDispatch::TestResponse.new
      category = create_service_category
      eob_form = @account.employee_onboarding_form.actor_form
      item_with_quantity = create_service_item_with_all_dynamic_section_fields(category.id, {quantity_visibility: true})
      form_data = construct_form_data(eob_form.fields, [item_with_quantity.id])
      @controller.response = response
      @controller.instance_variable_set(:@actor_data_attributes, form_data.deep_symbolize_keys!)
      @controller.instance_variable_set(:@onboarding_request, @account.employee_onboardings.last)
      @controller.send(:run_br_validation)
      @controller.response.status.should eql(200)
    end
  end

  def update_onboarding_emails(action = 'destroy')
    email_notifications = @account.email_notifications.where({ notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION})
    email_notifications.each do |email_notification|
      email_notification.workspace_id = action.eql?('create') ? Workspace.primary_workspace_display_id : nil
      email_notification.save!
    end
  end
end
