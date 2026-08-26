# frozen_string_literal: true
require 'spec_helper'
module EmployeeOnboarding
  RSpec.describe RequestsController, type: :controller, v2_controller: true do
    include OnboardingFormsHelper
    include TicketHelper
    include Catalog::ItemHelper
    include JsonPattern
    include ControllerTestHelper
    include GroupsTestHelper
    before do
      setup
      request.headers['X-Run-As-Requester'] = nil

      @account = Account.fetch_by_id(@account.id).make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      build_form if @account.employee_onboarding_form.nil?
      @account.employee_onboarding_form.update_active(true)
      @test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      @account.onboarding_kits.destroy_all
      @account.employee_onboardings.destroy_all
    end
    it 'onboarding request ticket without active eob' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(false)
      header_params
      @tmp_name = 'Test Template'
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: 'Child Template')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      get :tickets, params: construct_params(id: onb_req.display_id)[:params]
      assert_response(403)
      @account.employee_onboarding_form.update_active(true)
    end
    it 'onboarding request ticket' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @tmp_name = 'Test Template'
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: 'Child Template')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      allow_any_instance_of(OnboardingRequest).to receive(:ticket).and_return( double('ticket', onboarding_data: double('onboarding_data', field_data: [ {'label' => 'name', 'value' => 'testuser'}, {'label' => 'email', 'value' => ''}, {'label' => 'city', 'value' => 'coimbatore'} ])) )
      get :tickets, params: construct_params(id: onb_req.display_id)[:params]
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.any?).to(eq(true))
    end
    it 'onboarding request ticket - with awaiting_information' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @tmp_name = 'Test Template'
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: 'Child Template')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.save!
      get :tickets, params: construct_params(id: onb_req.display_id)[:params]
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['onboarding_tickets'].any?).to(eq(false))
    end
    it 'onboarding request - with no tickets' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @tmp_name = 'Test Template'
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: 'Child Template')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.save!
      get :tickets, params: construct_params(id: onb_req.display_id)[:params]
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['onboarding_tickets'].any?).to(eq(false))
    end

    private

    def header_params(header_email: 'testuseronboarding@yopmail.com')
      @requester = add_new_user(@account, email: header_email)
      @requester_group = add_requester_group(@account, @requester)
      update_form_group_v2(requester: ([@requester_group.id]))
      request.headers['X-Run-As-Requester'] = @requester.email
    end
  end
end
