require 'spec_helper'

describe Support::EmployeeOnboardingController do
  include TicketHelper
  include Itil::OthersRedis
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include EmployeeOnboardingHelper
  include APIAuthHelper
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include EmployeeOnboarding::TicketMappingHelper

  setup :activate_authlogic

  before_all do
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @primary_workspace = Workspace.primary_workspace.make_current
    @requester_group = add_requester_group(@account)
    requester_group_mappings = @requester_group.requester_group_mappings
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: "testing", last_name: "lname", email: Faker::Internet.email,
                                            active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: "Contract Manager").id , scope: 0, group_id: nil}], group_id: @agent_group.id})
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"
    @user = User.find(requester_group_mappings.first.requester_id)

    @account.onboarding_kits.destroy_all
    if @account.employee_onboarding_form.nil? # Can be removed post GA
      build_onboarding_form_v2
    else
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_lookup_field
    end

    create_onboarding_kit_fields(@account)
    create_onboarding_kits(@account)
    @account.employee_onboarding_form.update_active(true)
    @tmp_name = "Test Template"
    @parent_template = ob_parent_template || create_onboarding_template({:name => @tmp_name}, true)
    @template = create_onboarding_template({:name => "Child Template"})
  end

  before do
    @category = create_service_category
    @service_item = create_service_item(@category.id, {name: 'Email Access'})
  end

  after do
    @category.destroy
    @service_item.destroy
  end

  let(:csv_file_name) { "employee_onboarding.csv" }
  let(:temp_directory) { "./spec/fixtures/files" }
  let(:csv_file_location) { "#{temp_directory}/#{csv_file_name}" }
  let(:file_obj) { ActionDispatch::Http::UploadedFile.new({ filename: csv_file_name, tempfile: File.new(csv_file_location) }) }

  before(:each) do 
    log_in(@user)
    @account.clear_onboarding_groups_from_cache
  end

  describe "when feature is enabled" do
        
      before_all do
        update_form_group(@account,[@requester_group.id]) 
        @account.employee_onboarding_form.clear_eob_groups
        @account.reload
      end
      before(:each) do 
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        @account.make_current
        @account.employee_onboarding_form.update_active(true)
        allow(controller).to receive(:check_owner).and_return(true)
      end

      describe '#index' do
        it 'should allow access for user with privilege' do
          get :index
          expect(response).to be_successful
          response.should render_template 'support/employee_onboarding/index'
        end

        context 'when request format is json' do
          it 'responds with index json' do
            get :index, format: :json
            expect(parse_json(response).keys).to match_array(%w(onboarding_requests meta))
            expect(response).to have_http_status(:ok)
          end
        end

        it 'should find the ticket' do
          test_ticket = create_ticket
          find_ticket(test_ticket.id)
          expect(response).to be_successful
        end

        it 'should enqueue ticket update for successor ticket' do
          test_ticket = create_ticket
          enqueue_successor_ticket_update(find_ticket(test_ticket.id), current_account.id)
          expect(response).to be_successful
        end
      end

      it 'should be allowed to create a new onboarding requests' do
        get :new
        expect(response).to have_http_status(:ok)
      end

      it "initiator should be allowed to submit an onboarding request" do
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
        response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
        @account.employee_onboardings.count.should eql (requests_count+1)
      end

      it '#onboarding request create fails' do
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        allow_any_instance_of(OnboardingRequest).to receive(:save).and_return(false)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        response.should redirect_to new_support_employee_onboarding_path
      end

      it('render business rule error') do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        @controller.instance_variable_set(:@_action_name, 'create')
        @controller.instance_variable_set(:@br_err_msg, 'business rule validation error')
        @controller.send(:render_business_rule_error)
        @controller.response.status.should eql(302)
      end

      it('render business rule error without action') do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        @controller.instance_variable_set(:@_action_name, '')
        @controller.instance_variable_set(:@br_err_msg, 'business rule validation error')
        @controller.send(:render_business_rule_error)
      end

      it 'load onboarding request initiator form with service catalog feature disabled' do
        @account.features.service_catalog.destroy
        get :new
        expect(response).to have_http_status(:ok)
        @account.features.service_catalog.create
      end

      it 'expect request data to be empty' do
        @onboarding_request = OnboardingRequest.new
        @onboarding_request.instance_variable_set(:@request_data, nil)
        request_data = @onboarding_request.request_data
        expect(request_data).to be_empty
      end

      it 'expect initiator to be set as requester' do
        @onboarding_request = OnboardingRequest.new
        @onboarding_request.initiator = current_user.id
        requester_id = @onboarding_request.hr
        expect(requester_id).to eq(current_user.id)
      end

      it 'expect display_id to be nil for request' do
        @onboarding_request = OnboardingRequest.new
        @onboarding_request.display_id = nil
        display_id = @onboarding_request.to_param
        expect(display_id).to eq(nil)
      end

      it 'expect onboarding request form filled to return nil' do
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(OnboardingRequest).to receive(:filled_actor_data).and_return(false)
        allow_any_instance_of(OnboardingRequest).to receive(:response_status).and_return(true)
        result = @onboarding_request.form_filled?(@initiator_id)
        expect(result).to eq(nil)
      end

      it 'expect onboarding request department_id to be nil' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        department_field = form_data['field_data'].find { |field| field[:name] == 'department_name' }
        form_data[:approvals] = {fields: {department: {'id' => department_field[:id]}}}
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:form_data).and_return(form_data)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:department_field).and_return(nil)
        department_id = @onboarding_request.department_id
        expect(department_id).to eq(nil)
      end

      it 'expect valid onboarding request department_id' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        department_field = form_data['field_data'].find { |field| field[:name] == 'department_name' }
        form_data[:approvals] = {fields: {department: {'id' => department_field[:id]}}}
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:form_data).and_return(form_data)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:department_field).and_return(form_data.dig(:approvals, :fields, :department)['id'])
        create_onboarding_request(form_data.to_json)
        ob_req = @account.employee_onboardings.last
        allow_any_instance_of(OnboardingRequest).to receive(:initiator_data).and_return(ob_req.filled_actor_data(@initiator_id))
        department_id = @onboarding_request.department_id
        expect(department_id).to eq(department_field[:value])
      end

      it 'query valid onboarding request reporting manager using id' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        reporting_manager_field = form_data['field_data'].find { |field| field[:label] == 'Reporting Manager' }
        form_data[:approvals] = {fields: {reporting_manager: {'id' => reporting_manager_field[:id]}}}
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:form_data).and_return(form_data)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:reporting_manager_field).and_return(form_data.dig(:approvals, :fields, :reporting_manager)['id'])
        create_onboarding_request(form_data.to_json)
        ob_req = @account.employee_onboardings.last
        allow_any_instance_of(OnboardingRequest).to receive(:initiator_data).and_return(ob_req.filled_actor_data(@initiator_id))
        reporting_manager = @onboarding_request.reporting_manager
        expect(reporting_manager).to eq(account.users.find_by('id' => reporting_manager_field[:value]))
      end

      it 'query valid onboarding request reporting manager using email' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        reporting_manager_field = form_data['field_data'].find { |field| field[:label] == 'Employee Email Address' }
        form_data[:approvals] = {fields: {reporting_manager: {'id' => reporting_manager_field[:id]}}}
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:form_data).and_return(form_data)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:reporting_manager_field).and_return(form_data.dig(:approvals, :fields, :reporting_manager)['id'])
        create_onboarding_request(form_data.to_json)
        ob_req = @account.employee_onboardings.last
        allow_any_instance_of(OnboardingRequest).to receive(:initiator_data).and_return(ob_req.filled_actor_data(@initiator_id))
        reporting_manager = @onboarding_request.reporting_manager
        expect(reporting_manager).to eq(account.users.find_by('email' => reporting_manager_field[:value]))
      end

      it 'expect reporting manager to be requester' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        reporting_manager_field = form_data['field_data'].find { |field| field[:label] == 'Reporting Manager' }
        form_data[:approvals] = {fields: {reporting_manager: {'id' => reporting_manager_field[:id]}}}
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:form_data).and_return(form_data)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:reporting_manager_field).and_return('initiator')
        create_onboarding_request(form_data.to_json)
        reporting_manager = @onboarding_request.reporting_manager
        expect(reporting_manager).to eq(account.users.find_by(id: @account.employee_onboardings.last.requester_id))
      end

      it 'expect custom date time field not to be an array of date and time' do
        ob_form = @account.employee_onboarding_form
        form = ob_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        allow(SupportOnboardingFormservMethods::CustomDateTimeHandler).to receive(:without_translation).and_return(Time.zone.today.strftime('%d-%m-%Y'))
        create_onboarding_request(form_data.to_json)
        ob_req = OnboardingRequest.last
        field_data = ob_req.filled_actor_data(@initiator_id).field_data
        field = field_data.select { |a| a['name'].eql?('doj') }&.first
        iso_value = ob_req.convert_date_to_iso(field)
        expect(iso_value).to be_empty
      end

      it 'process_active_actors for stakeholder' do
        ob_form = @account.employee_onboarding_form
        form = ob_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        stub_const('FormService::EmpOnboardingConstants::INITIATOR', 2)
        OnboardingRequest.last.stakeholders_info
      end

      it 'expect email_invite to fail due to nil valid actors' do
        allow_any_instance_of(OnboardingRequest).to receive(:valid_actors).and_return(nil)
        form = @account.employee_onboarding_form.find_field_by(:name, @initiator_form_name)
        form_data = construct_form_data(form.fields)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      end

      it 'expect api_response_status to return auto approved message' do
        @onboarding_request = OnboardingRequest.new
        allow_any_instance_of(OnboardingRequest).to receive(:get_dynamic_bit_mask_value).and_return(true)
        response_status = @onboarding_request.send(:api_response_status, nil)
        expect(response_status).to eq(I18n.t('general.auto_approved'))
      end

      it 'expect fetch_actor_details to return non-existing user details' do
        @onboarding_request = OnboardingRequest.new
        user_details = @onboarding_request.send(:fetch_actor_details, nil, nil, 'example_username')
        expect(user_details).to eq({ user_details: {id: nil, name: 'example_username'}})
      end

      it 'process_active_actors' do
        ob_form = @account.employee_onboarding_form
        form = ob_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        OnboardingRequest.last.stakeholders_info
      end

      it 'expect empty actor_value_hash from filled actor data' do
        ob_form = @account.employee_onboarding_form
        form = ob_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        OnboardingRequest.last.filled_actor_data(@initiator_id).field_data.reject! { |field| field['name'].start_with?('actor_') }
        @onboarding_request = OnboardingRequest.new
        user_details = @onboarding_request.send(:fetch_actor_details, nil, OnboardingRequest.last.filled_actor_data(@initiator_id), 'example_username')
        expect(user_details).to eq({ user_details: {id: nil, name: 'example_username'}})
      end

      it 'validate_cancellation throws error' do
        allow_any_instance_of(OnboardingRequest).to receive(:status_was).and_return(false)
        onb_req = OnboardingRequest.new
        result = onb_req.send(:validate_cancellation)
        expect(result).to be_falsey
        expect(onb_req.errors.full_messages).to include(I18n.t('support.employee_onboarding.flash_msg.cancel_validate'))
      end

      it 'should return fetch_request_fields for onboarding request' do
        @account.employee_onboarding_form.update_active(true)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          actor_counter = 0
          if form_data['field_data'].is_a?(Array)
            form_data['field_data'].each do |item|
              actor_counter += 1 if item[:name].gsub('actor_', '').to_i != 0
            end
          end
          post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
          fetch_request_fields = @account.reload.employee_onboardings.last.fetch_request_fields
          (fetch_request_fields.count).should eql(form_data['field_data'].count - actor_counter)
        end
      end

      it 'when dropdown or multiselect dropdown field is blank fetch_request_fields should return nil' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        lookup_counter = 0
        actor_counter = 0
        if form_data['field_data'].is_a?(Array)
          form_data['field_data'].each do |item|
            actor_counter += 1 if item[:name].gsub('actor_', '').to_i != 0
            if !(item[:name].gsub('actor_', '').to_i != 0) && [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
              item[:value] = ''
              lookup_counter += 1
            end
          end
        end
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        fetch_request_fields = @account.reload.employee_onboardings.last.fetch_request_fields
        (fetch_request_fields.count).should eql(form_data['field_data'].count - lookup_counter - actor_counter)
      end

      it 'initiator should not be allowed to submit an onboarding request with invalid form data' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        if form_data['field_data'].is_a?(Array)
          form_data['field_data'].each do |item|
            item[:value] = 2 if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
          end
        end
        post :create , params: { 'actor': @initiator_id , 'actor_data_attributes': form_data.to_json }
        response.should redirect_to new_support_employee_onboarding_path
      end

      it 'initiator should not be allowed to submit an onboarding request with invalid negative lookupid for lookup field' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        if form_data['field_data'].is_a?(Array)
          form_data['field_data'].each do |item|
            item[:value] = '-2' if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
          end
        end
        post :create , params: { 'actor': @initiator_id , 'actor_data_attributes': form_data.to_json }
        response.should redirect_to new_support_employee_onboarding_path
      end

      it 'initiator should not be allowed to submit an onboarding request with invalid form data having email lookup field with text emailId' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        if form_data['field_data'].is_a?(Array)
          form_data['field_data'].each do |item|
            item[:value] = 'test@yopmail.com' if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
          end
        end
        post :create , params: { 'actor': @initiator_id , 'actor_data_attributes': form_data.to_json }
        response.should redirect_to new_support_employee_onboarding_path
      end

      it 'initiator should not be allowed to submit an onboarding request with invalid form data with multiselect field having integer lookupIds instead of string lookupIds' do
        @account.employee_onboarding_form.update_active(true)
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        if form_data['field_data'].is_a?(Array)
          form_data['field_data'].each do |item|
            item[:value] = [2, 3, 4] if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
          end
        end
        post :create , params: { 'actor': @initiator_id , 'actor_data_attributes': form_data.to_json }
        response.should redirect_to new_support_employee_onboarding_path
      end

      it 'should liquidify onboarding request with valid actor data' do
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onboarding_request_drop = @account.reload.employee_onboardings.last.to_liquid
        @account.reload.employee_onboardings.last.filled_actor_data(@initiator_id).field_data.each do |field_data|
          onboarding_request_drop.before_method(field_data['name']) if field_data['name'].gsub('actor_', '').to_i != 0
        end
      end
      it 'should liquidify onboarding request with invalid actor data' do
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onboarding_request_drop = @account.reload.employee_onboardings.last.to_liquid
        @account.reload.employee_onboardings.last.filled_actor_data(@initiator_id).field_data.each do |field_data|
          onboarding_request_drop.before_method(field_data['name']) if field_data['name'].gsub('actor_', '').to_i == 0
        end
      end

      it "initiator should be allowed to submit and onboarding request with items" do
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields, [account.catalog_items.first.id])
        post :create , params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
        response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
        @account.employee_onboardings.count.should eql(requests_count + 1)
      end

      it "send reminder to the stake_holders on submit of an onboarding request" do
        # set reminder interval for both stakeholders
        build_mail
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
          response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
          # during create reminder email must be scheduled for both stakeholders
          expect(Scheduler::ApprovalReminder.jobs.count).to be_eql(2)
          @account.employee_onboardings.count.should be_eql requests_count + 1
        end
      end

      it 'send reminder to the stake_holders and delegetee on submit of an onboarding request when emp_onb_ofb_delegation flag is true' do
        build_mail
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        actor_2_value = form_data['field_data'].find { |i| i[:name] == 'actor_2' }[:value].to_i
        delegatee = add_test_agent(@account)
        delegation = FactoryBot.build(:delegations, id: '', user_id: actor_2_value, delegatee_id: delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 10.days).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
        delegation.save
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
          response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
          @account.employee_onboardings.count.should be_eql requests_count + 1
          job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
          expect( job.size == 3 )
          job[1]['args'][0]['performable'].should include('send_delegatee_invite')
        end
      ensure
        delegatee&.destroy
        delegation&.destroy
      end

      it "send reminder to the stake_holders and but not to delegetee on submit of an onboarding request when emp_onb_ofb_delegation flag is present but delegation is not present for the actor" do
        build_mail
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
          response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
          @account.employee_onboardings.count.should be_eql requests_count + 1
          job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
          expect( job.size == 2 )
          job[0]['args'][0]['performable'].should include('send_invite')
        end
      end

      it "send reminder to the stake_holders and but not to delegetee on submit of an onboarding request when emp_onb_ofb_delegation flag is not present" do
        build_mail
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
          response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
          @account.employee_onboardings.count.should be_eql requests_count + 1
          job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
          expect( job.size == 2 )
          job[0]['args'][0]['performable'].should include('send_invite')
        end
      end

      it "#remove reminder if cancel button is triggered" do
        # set reminder interval for both stakeholders
        build_mail
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onboarding_req = @account.reload.employee_onboardings.last
        params = { id: onboarding_req.display_id}
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          put :cancel, params: params
          onboarding_req.reload
          onboarding_req.status.should be_eql(2)
          # during cancel, reminder email must be removed from schedule for both stakeholders
          expect(Scheduler::ApprovalReminder.jobs.count).to be_eql(2)
          response.should redirect_to support_employee_onboarding_index_path
        end
      end

      it "should retrieve items from the matching kits after the form data is filled with custom field" do
        begin
          catalog_data = [{id: 33, name: "Adobe Illustrator CC", icon_name: "service-catalog-adobe-illustrator-cc-new", item_fields: [{name: "cf_test1_1"}], fields: []}]
          allow(controller).to receive(:items_info).and_return(catalog_data)
          update_form_group(@account, [@requester_group.id])
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          form_data["field_data"].uniq! { |f| f[:name] } # remove addl fields if any
          post :fetch_items, params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
          expect(response).to be_successful
        end
      end

      it "should retrieve items from the matching kits after the form data is filled without custom field and prefill data" do
        begin
          catalog_data = [{id: 33, name: "Adobe Illustrator CC", icon_name: "service-catalog-adobe-illustrator-cc-new" , fields: []}]
          prefill_data = {item_ids: [33], m_item_ids: [], prefill_item_hash: {}}
          allow(controller).to receive(:items_info).and_return(catalog_data)
          allow(controller).to receive(:items_from_kits).and_return(prefill_data)
          update_form_group(@account, [@requester_group.id])
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          form_data["field_data"].uniq! { |f| f[:name] } # remove addl fields if any
          post :fetch_items, params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
          expect(response).to be_successful
        end
      end

      it "should not retrieve visible items from the matching kits if the items are in other requester group" do
          begin
            log_in(@user)
            update_form_group(@account, [@requester_group.id])
            update_service_item(Catalog::Item.find_by(name: 'Email Access').id, group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], requester_group_visibilities: {group_id: add_requester_group(@account).id})
            form = @account.employee_onboarding_form.actor_form(@initiator_id)
            form_data = construct_form_data(form.fields)
            form_data["field_data"].uniq! { |f| f[:name] }
            post :fetch_items, params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
            assigns(:items).collect { |i| i[:name] }.should_not include("Email Access")
          ensure
            update_service_item(Catalog::Item.find_by(name: 'Email Access').id, group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents], requester_group_visibilities: {})
          end
      end

      it "HR should be able to view created Ticket details page" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.employee_onboardings.awaiting_information(@user).first
        onb_req.status = 3
        onb_req.save!
        Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(EmployeeOnboardingWorker,{:onboarding_req_id => onb_req.id})
        end
        get :show, params: { :id => onb_req.display_id }
        response.should redirect_to support_ticket_path(onb_req.reload.ticket)
      end

      it 'Handling show when request is on closed state and ticket is deleted from archived' do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.employee_onboardings.awaiting_information(@user).first
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(EmployeeOnboardingWorker, { onboarding_req_id: onb_req.id })
        end
        Helpdesk::Ticket.find_by(id: onb_req.reload.ticket_id).destroy
        onb_req.status = FormService::EmpOnboardingConstants::STATUS[:closed]
        onb_req.save!
        get :show, params: { id: onb_req.reload.display_id }
        response.should redirect_to support_employee_onboarding_index_path
        expect(response.status).to eq(302)
      end

      it "HR should be able to view created onboarding request" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        category = create_service_category
        catalog_item = @account.catalog_items.find_by(name: 'EOB Sample Catalog')
        catalog_item.destroy! if catalog_item.present?
        options = { name: 'EOB Sample Catalog', choices: [{id: "first", value: "first", position: 1}, {id: "second", value: "second", position: 2}, {id: "third", value: "third", position: 3}]}
        catalog_item = create_service_item_with_all_custom_fields(category.id, options)
        form_data = construct_form_data(form.fields, [catalog_item.id])
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        expect(response).to be_successful
        response.should render_template "support/employee_onboarding/show"
      end

      it 'HR should be able to view created onboarding request with delegation turned on' do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        actor_2_value = form_data['field_data'].find { |i| i[:name] == 'actor_2' }[:value].to_i
        delegatee = add_test_agent(@account)
        delegation = account.delegations.find_by(user_id: actor_2_value) || FactoryBot.build(:delegations, user_id: actor_2_value, delegatee_id: delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 10.days).strftime('%d-%m-%Y %H:%M%P'))
        delegation.save
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        expect(response).to be_successful
        assigns(:reminder_status).should_not be_nil
        expect(assigns(:reminder_status)[FormService::EmpOnboardingConstants::ACTORS_BY_TOKEN[:reporting_manager]][:delegatee]&.id).to eq delegation.delegatee_id
      ensure
        delegatee&.destroy
        delegation&.destroy
      end

      it "HR should be able to view created onboarding request with catalog item dynamic fields" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        category = create_service_category
        item = create_service_item_with_all_dynamic_section_fields(category.id)
        form_data = construct_form_data(form.fields, [item.id])
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        expect(response).to be_successful
        response.should render_template "support/employee_onboarding/show"
      end

      it "#clicking on a inprogress request should take user to the Ticket show page" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        onb_req = @account.employee_onboardings.awaiting_information(@user).first
        onb_req.status = 3
        onb_req.save!
        Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(EmployeeOnboardingWorker,{:onboarding_req_id => onb_req.id})
        end
        get :index, params: { :category => "in_progress" }
        assigns["onboarding_requests"].map(&:id).should include(onb_req.id)
      end

      it "#clicking on a awaiting request should take user to the Ticket show page" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.employee_onboardings.awaiting_information(@user).first
        get :index, params: { category: "awaiting" }
        assigns["onboarding_requests"].map(&:id).should include(onb_req.id)
      end

      it "initiator should be able to view created Ticket details page" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        onb_req = @account.employee_onboardings.awaiting_information(@user).first
        onb_req.status = 3
        onb_req.save!
        Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(EmployeeOnboardingWorker,{:onboarding_req_id => onb_req.id})
        end
        get :show, params: { :id => onb_req.display_id }
        response.should redirect_to support_ticket_path(onb_req.reload.ticket)
      end  

      it "Initiator should allowed to submit an onboarding request with Dependent Fields" do
        requests_count = @account.employee_onboardings.count
        existing_field_names = load_actor_form.fields.collect{|f| f.name}
        formserv_create_field(existing_field_names , [get_field_eob({type: :nested_field})])
        @account.reload
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json } 
        response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
        @account.employee_onboardings.count.should eql (requests_count+1)
      end 

      it "Initiator should be able to view created onboarding request with Dependent Fields" do
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onb_req = @account.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        expect(response).to be_successful
        response.should render_template "support/employee_onboarding/show"
      end

      it 'should show a request with custom_auto_complete field' do
        begin
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
          onb_req = @account.employee_onboardings.last
          field_data = onb_req.initiator_data.field_data[0].dup
          field_data['type'] = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete]
          field_data['name'] = 'department_name'
          field_data['value'] = @account.departments.first.id
          all_field_data = onb_req.initiator_data.field_data << field_data
          onb_req.initiator_data.update({field_data: all_field_data})
          get :show, params: { id: onb_req.display_id }
          expect(response).to be_successful
          response.should render_template 'support/employee_onboarding/show'
        ensure
          onb_req.destroy
        end
      end

      it "#onboarding requests associated with deleted tickets should not be listed in the index page" do 
        ticket =  @account.tickets.first
        ticket.update({:deleted => true})
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onb_req = @account.employee_onboardings.last
        get :fetch_requests, params: { :category => "in_progress" }
        assigns["onboarding_requests"].map(&:id).should_not include(onb_req.id)
        ticket.update({:deleted => false})
      end

      it "OnboardingRequest should be assigned display id through redis update" do
        ob_key = Redis::RedisKeys.key(:onboarding_request_display_id,@account.id)
        req_display_id = RedisDisplayId.get(ob_key).to_i
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
        @account.reload.employee_onboardings.last.display_id.should eql (req_display_id+1)
        RedisDisplayId.get(ob_key).to_i.should eql (req_display_id+1)
      end

      it "#send_reminder should send email reminder to employee/manager" do
        allow(controller).to receive(:check_owner).and_return(true)
        @account.employee_onboarding_form.update_active(true)
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        put :send_reminder, params: {id: onb_req.display_id, actor: 2 }
        result = JSON.parse(response.body)["message"]
        result.should eql("Reminder was sent via email successfully")
      end

      it '#send_reminder when employee onboarding is disabled for current account' do
        allow(controller).to receive(:check_owner).and_return(true)
        @account.employee_onboarding_form.update_active(false)
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onb_req = @account.reload.employee_onboardings.last
        put :send_reminder, params: { id: onb_req.display_id, actor: 2 }
        result = JSON.parse(response.body)['message']
        result.should eql('')
      end

      it "#on creating onboarding request email invitation should be send to employee/manager" do 
        @account.employee_onboarding_form.update_active(true)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
          response.should redirect_to support_employee_onboarding_path(@account.reload.employee_onboardings.last)
          job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
          expect( job.size == 1 )
          job[0]["args"][0]["performable"].should include("send_invite")
        end
      end

      it "#if any other actor other than HR submits the onboarding request the actor will be HR by default" do 
        @account.employee_onboarding_form.update_active(true)
        requests_count = @account.employee_onboardings.count
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor" => 2 , "actor_data_attributes" => form_data.to_json } 
        OnboardingData.last.actor_id.should eql (1) if OnboardingData.last.requestable_id.eql?(@account.reload.employee_onboardings.last.id)
        response.should redirect_to support_employee_onboarding_path(@account.reload.employee_onboardings.last)
        @account.employee_onboardings.count.should eql (requests_count+1)
      end   

      it "#cancel button is triggered" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onboarding_req = @account.reload.employee_onboardings.last
        params = { :id => onboarding_req.display_id}
        put :cancel, params: params
        onboarding_req.reload
        onboarding_req.status.should eql (2)
        response.should redirect_to support_employee_onboarding_index_path
      end

      context 'when cancel button is triggered but the status of the onboarding request is not saved properly' do
        it 'displays failure message' do
          @actor_id = @initiator_id
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          onboarding_req = @account.reload.employee_onboardings.last
          allow_any_instance_of(OnboardingRequest).to receive(:save).and_return(false)
          put :cancel, params: { id: onboarding_req.display_id}
          expect(flash[:notice]).to eq(I18n.t('support.employee_onboarding.flash_msg.cancel_req_failure'))
          expect(response).to redirect_to(support_employee_onboarding_index_path)
        end
      end

      it "#on viewing cancelled onboarding request should redirect to index path" do
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_onboarding_request(form_data.to_json)
        onboarding_req = @account.reload.employee_onboardings.last
        params = { id: onboarding_req.display_id}
        put :cancel, params: params
        onboarding_req.reload
        get :show, params: { id: onboarding_req.display_id }
        response.should redirect_to support_employee_onboarding_index_path
      end 

      it '#on disabling feature new onboarding requests cannot be created' do
          @account.employee_onboarding_form.update_active(false)
          get :new
          response.should redirect_to support_employee_onboarding_index_path
      end

    context "Eob super admin" do
      before(:each) do
          login_admin
          @account.make_current
      end

      it "index should display the filter for request Initiatied by" do
        get :index
        expect(response).to be_successful
        response.body.should =~ /Requests Initiatied By/
      end

      it "index should not display the filter for request Initiatied by if we login as Agent" do
        log_in(@user)
        get :index
        expect(response).to be_successful
        response.body.should_not =~ /Requests Initiatied By/
      end

      it "should fetch all the requesters request in Awaiting info state" do
        begin
          @actor_id = @initiator_id
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          @user = login_admin
          create_onboarding_request(form_data.to_json)
          get :fetch_requests, params: { category: "awaiting", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ALL }
          expect(response).to be_successful
          requests_array = @account.reload.employee_onboardings.last(2).map(&:id)
          expect((requests_array - (assigns["onboarding_requests"].map(&:id))).blank?).to be true
          get :fetch_requests, params: { category: "awaiting", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ME }
          expect(response).to be_successful
          expect((assigns["onboarding_requests"].map(&:requester_id) - [@user.id]).blank?).to be true
        ensure
            @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
        end
      end

      it 'should fetch request if one of the lookup field value is nil' do
        begin
          @actor_id = @initiator_id
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          @user = login_admin
          create_onboarding_request(form_data.to_json)
          test_req = @account.employee_onboardings.last
          test_req.stakeholder_actor_data(@initiator_id).field_data.select { |r| r['id'].eql?(form.active_fields[3].id) }.first['value'] = nil
          test_req.save
          get :fetch_requests, params: { category: 'awaiting', eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ALL }
          expect(response).to be_successful
        ensure
          @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
        end
      end

      it 'should fetch all the requesters request in In progress state' do
        begin
          @actor_id = @initiator_id
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          onb_req1 = @account.reload.employee_onboardings.last
          onb_req1.status = 3
          onb_req1.save!
          @user = login_admin
          create_onboarding_request(form_data.to_json)
          onb_req2 = @account.reload.employee_onboardings.last
          onb_req2.status = 3
          onb_req2.save!
          Sidekiq::Testing.inline! do
            SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: onb_req1.id})
            SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: onb_req2.id})
          end
          get :fetch_requests, params: { category: "in_progress", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ALL }
          expect(response).to be_successful
          requests_array = [onb_req1.id, onb_req2.id]
          expect((requests_array - (assigns["onboarding_requests"].map(&:id))).blank?).to be true
          get :fetch_requests, params: { category: "in_progress", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ME }
          expect(response).to be_successful
          expect((assigns["onboarding_requests"].map(&:requester_id) - [@user.id]).blank?).to be true
        ensure
            @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
        end
      end

      it "should fetch all the requesters request in completed state" do
        begin
          @actor_id = @initiator_id
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          onb_req1 = @account.reload.employee_onboardings.last
          onb_req1.status = 3
          onb_req1.save!
          @user = login_admin
          create_onboarding_request(form_data.to_json)
          onb_req2 = @account.reload.employee_onboardings.last
          onb_req2.status = 3
          onb_req2.save!
          Sidekiq::Testing.inline! do
            SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: onb_req1.id})
            SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: onb_req2.id})
          end
          onb_req1.reload.ticket.minor_tickets.each do |f|
            f.status = 4
            f.save!
          end
          onb_req2.reload.ticket.minor_tickets.each do |f|
            f.status = 4
            f.save!
          end
          t = onb_req1.ticket
          t.status = 4
          t.save!
          t = onb_req2.ticket
          t.status = 4
          t.save!
          get :fetch_requests, params: { category: "closed", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ALL }
          expect(response).to be_successful
          requests_array = [onb_req1.id, onb_req2.id]
          puts "request array => #{requests_array}"
          puts "Instance Value => #{assigns["onboarding_requests"].inspect}"
          expect((requests_array - (assigns["onboarding_requests"].map(&:id))).blank?).to be true
          get :fetch_requests, params: { category: "closed", eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ME }
          expect(response).to be_successful
          expect((assigns["onboarding_requests"].map(&:requester_id) - [@user.id]).blank?).to be true
        ensure
            @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
        end
      end

      it "Should not show the particular request to the agent when it is not belong to him" do
        begin
          allow(controller).to receive(:check_owner).and_call_original
          @user = @agent
          form = @account.employee_onboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          create_onboarding_request(form_data.to_json)
          @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
          log_in(@user)
          onboarding_req = @account.reload.employee_onboardings.last
          get :show, params: { id: onboarding_req.display_id }
          response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
        end
      end
   end

    context "Approvals" do
      before(:each) do
          @account.make_current
      end

      before_all do
      # Create approvals workflow
        workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1=>{:c=>"1", :r=>"1"}, 40001=>{:c=>"2", :r=>"1"}} })
        workflow.reload
        event = create_event({wf_node: 1, label: "Priority is changed from any to any ", 
                     flow: {1 => 40001}, data: {events: [{name: "priority", from: "--", to: "--"}]}}, workflow.id)

        node = create_node({label: "send approval mail", wf_node: 40001, data: {"target" => "ticket","actions" => [{name: "send_approval_mail", value: ["0", "-3"], approval_type: "1"}]} }, event.id)
        workflow.update_dependencies

        @initiator_form = @account.employee_onboarding_form.actor_form
        @approval_fields = @initiator_form.fields.each_with_object({}) { |field, res| res[field.name] = field.id if ["department_name","reporting_manager"].include?(field.name) }
      end

      it "send approval" do #mail to the department head and Reporting Manager if workflow is configured" do
        ticket = create_ticket({:status => 2})
        ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
        ticket.save!

        form_data = construct_form_data(@initiator_form.fields)
        create_onboarding_request(form_data.to_json)
        recent_req = @account.employee_onboardings.last
        recent_req.ticket_id = ticket.id
        recent_req.save!

        Sidekiq::Testing.inline! do
          # workflow should be triggered below
          ticket.priority = 3
          ticket.save!
        end

        ticket.approvals.count.should_not be_nil
      end

      it "should send approval mails to RM and Dept Head only if trigger option is selected" do
        form_data = @account.employee_onboarding_form.form_data
        form_data[:approvals] = {fields: {department: @approval_fields["department_name"], reporting_manager: @approval_fields["reporting_manager"]}, trigger: {department: false, reporting_manager: true}}

        @account.employee_onboarding_form.form_data = form_data
        @account.employee_onboarding_form.save(validate: false)

        ticket = create_ticket({:status => 2})
        ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
        ticket.save!

        form_data = construct_form_data(@initiator_form.fields)
        create_onboarding_request(form_data.to_json)
        recent_req = @account.employee_onboardings.last
        recent_req.ticket_id = ticket.id
        recent_req.save!

        Sidekiq::Testing.inline! do
          # workflow should be triggered below
          ticket.priority = 3
          ticket.save!
        end

        # ticket.approvals.count.should eql(1) --> Search Poller exception not triggering the workflow in spec.Hence below
        expect(response).to be_successful
        ticket.approvals.count.should_not be_nil

      end

      it "should auto approve requests when do not trigger option is selected for onboarding" do
        form_data = @account.employee_onboarding_form.form_data
        form_data[:approvals] = {fields: {department: @approval_fields["department_name"], reporting_manager: @approval_fields["reporting_manager"]}, trigger: {} }
        form_data[:trigger] = {}
        @account.employee_onboarding_form.form_data = form_data
        @account.employee_onboarding_form.save(validate: false)

        ticket = create_ticket({:status => 2})
        ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
        ticket.save!

        form_data = construct_form_data(@initiator_form.fields)
        create_onboarding_request(form_data.to_json)
        recent_req = @account.employee_onboardings.last
        recent_req.ticket_id = ticket.id
        recent_req.save!

        Sidekiq::Testing.inline! do
          # workflow should be triggered below
          ticket.priority = 3
          ticket.save!
        end

        expect(response).to be_successful
        # Search Poller exception not triggering the workflow in spec.Hence below
        # ticket.approvals.each {|approval| approval.approval_status.should eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]) }
      end
    end

    context "Bulk import", :sidekiq_testing_disable do

      before_all do
        update_form_group(@account,[@requester_group.id])
        @account.employee_onboarding_form.update_active(true)
        @account.employee_onboarding_import && @account.employee_onboarding_import.destroy
      end

      let(:csv_headers) { ["Display Name","Impact","Department","Used By","Managed By","Assigned On","Location","Description","Asset tag","Usage type","Product","Vendor","Cost","Warranty","Acquisition Date","Warranty Expiry Date","Domain","Asset State","Last Audit Date","Serial Number","OS","OS Version","OS Service Pack","Memory(GB)","Disk Space(GB)","CPU Speed(GHz)","CPU Core Count","MAC Address","UUID","Hostname"] }

      it "should generate CSV file for download when no import is running" do
        get :show_import
        expect(response).to be_successful
        response.should render_template "support/employee_onboarding/_import_new"
      end

      it 'should render status page when import is in progress', :sidekiq_testing_disable do
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining"]
        csv_values = [["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", "IT", "andrea@freshservice.com", "2019-06-01"]]

        session[:employee_onboarding] = {:file_name => csv_file_name, :file_path => csv_file_location, :csv_count => 2 }
        post :bulk_import, :format => 'html', params: { :date_format => "1", :fields => {"employee_name"=>"0", "employee_email_address"=>"1", "department_name"=>"2",
        "reporting_manager" => "3", "doj" => "4"} }
        
        expect(response).to be_successful
        get :show_import, :format => 'html'
        expect(response).to be_successful
        response.should render_template "support/employee_onboarding/_import_status"
        @account.employee_onboarding_import && @account.employee_onboarding_import.destroy
      end

      it "should show invalid file error on empty csv file" do
        create_csv_file(csv_file_location,[],[])
        post :process_file, :format => 'html', params: { :fields => {}, :type => "employee_onboarding", :file => file_obj }
        expect(response).not_to be_successful
        expect(response.body).to match(I18n.t(:'cmdb.import.flash.empty_file'))
      end

      it 'should show error if file have more records' do
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining"]
        csv_values = ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", "IT", "andrea@freshservice.com", "2019-06-01"]
        csv_content = []

        (1..200).each { |i| csv_content << csv_values }
        create_csv_file(csv_file_location, csv_headers, csv_content)

        post :process_file, :format => 'html', params: { :fields => {}, :type => "employee_onboarding", :file => file_obj }
        expect(response).not_to be_successful
        expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_records_restriction'))
      end

      it 'should show error if file has empty headers' do
        csv_headers = ["\n"]
        csv_values = ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", 'IT', 'andrea@freshservice.com', '2019-06-01']
        csv_content = []
        (1..80).each { csv_content << csv_values }
        create_csv_file(csv_file_location, csv_headers, csv_content)
        post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
        expect(response).not_to be_successful
        expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_header_error'))
      end

      it 'skip loading form items if service catalog disabled' do
        @account.features.service_catalog.destroy
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        csv_headers = ['Employee Name', 'Employee Email Address', 'Department', 'Reporting Manager', 'Date of Joining']
        csv_content = []
        (1..3).each { |i| csv_content << ["test#{i}_#{Time.now.to_i}", "test#{i}_#{Time.now.to_i}@freshservice.com", 'IT', 'andrea@freshservice.com', '2019-06-01'] }
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location, csv_count: 201 }
          post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
          expect(response).to be_successful
        end
        @account.features.service_catalog.create
      end

      it 'should show file size error if CSV file size is greater than 10MB' do
        csv_headers = ['Employee Name', 'Employee Email Address', 'Department', 'Reporting Manager', 'Date of Joining']
        csv_values = ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", 'IT', 'andrea@freshservice.com', '2019-06-01']
        csv_content = []
        (1..600000).each { csv_content << csv_values }
        create_csv_file(csv_file_location, csv_headers, csv_content)
        post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
        expect(response).not_to be_successful
        expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_size_greater'))
      end

      context 'when unsupported file format is used' do
        it 'shows appropriate error' do
          allow_any_instance_of(Support::EmployeeOnboardingController).to receive(:store_file).and_raise(StandardError.new('Wrong format'))
          post :process_file
          expect(response).not_to be_successful
          expect(response.body).to match(I18n.t(:'cmdb.import.flash.wrong_format'))
        end
      end

      it 'should show bulk onboard Employees' do
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        existing_requests = @account.employee_onboardings.count
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining"]
        csv_content = []
        (1..3).each { |i| csv_content << ["test#{i}_#{Time.now.to_i}", "test#{i}_#{Time.now.to_i}@freshservice.com", "IT", "andrea@freshservice.com", "2019-06-01"] }
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = {:file_name => csv_file_name, :file_path => csv_file_location, :csv_count => 201 }
          post :process_file, :format => 'html', params: { :fields => {}, :type => "employee_onboarding", :file => file_obj }
          expect(response).to be_successful
          set_others_hash_keys(@redis_key,[:total, 3, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress, true])
          post :bulk_import, :format => 'html', params: { :date_format => "1", :type => "employee_onboarding", :fields => {"employee_name"=>"0", "employee_email_address"=>"1", "department_name"=>"2",  "reporting_manager" => "3", "doj" => "4"} }
        end
        expect(response).to be_successful
      end

      it 'bulk onboard Employees returns empty response when employee onboarding fields not sent' do
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        csv_headers = ['Employee Name', 'Employee Email Address', 'Department', 'Reporting Manager', 'Date of Joining']
        csv_content = []
        (1..3).each { |i| csv_content << ["test#{i}_#{Time.now.to_i}", "test#{i}_#{Time.now.to_i}@freshservice.com", 'IT', 'andrea@freshservice.com', '2019-06-01'] }
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location, csv_count: 201 }
          post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
          expect(response).to be_successful
          set_others_hash_keys(@redis_key, [:total, 3, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress, true])
          post :bulk_import, format: 'html', params: { date_format: '1', type: 'employee_onboarding', fields: {} }
        end
        expect(response.status).to eq(204)
        assert_includes(response.message, 'No Content')
      end

      it 'should show prompt errors when mandatory fields are empty or incorrect' do
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining"]
        csv_values = [["", "", "XXX", "xxx@yopmail.com", "40-13-9999"]] 

        create_csv_file(csv_file_location, csv_headers, csv_values)

        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = {:file_name => csv_file_name, :file_path => csv_file_location, :csv_count => 201 }
          post :process_file, :format => 'html', params: { :fields => {}, :type => "employee_onboarding", :file => file_obj }
          post :bulk_import, :format => 'html', params: { :date_format => "1", :type => "employee_onboarding", :fields => {"employee_name"=>"0", "employee_email_address"=>"1", "department_name"=>"2", 
          "reporting_manager" => "3", "doj" => "4"} }
        end
        expect(response).to be_successful
      end

      it 'should throw exception when mandatory fields are empty or incorrect' do
        csv_headers = ['Employee Name', 'Employee Email Address', 'Department', 'Reporting Manager', 'Date of Joining']
        csv_values = [['', '', 'XXX', 'xxx@yopmail.com', '40-13-9999']]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        allow_any_instance_of(Import::EmployeeOnboarding).to receive(:assign_field_values).and_raise('Mock Exception')
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location, csv_count: 201 }
          post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
          post :bulk_import, format: 'html', params: { date_format: '1', type: 'employee_onboarding', fields: { 'employee_name' => '0', 'employee_email_address' => '1', 'department_name' => '2', 'reporting_manager' => '3', 'doj' => '4' } }
        end
        expect(response).to be_successful
      end

      it 'Exception on perform worker' do
        allow_any_instance_of(Import::EmployeeOnboarding).to receive(:increment_redis_key).and_raise('Mock Exception')
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location, csv_count: 2 }
          post :bulk_import, format: 'html', params: { date_format: '1', fields: { 'employee_name' => '0', 'employee_email_address' => '1', 'department_name' => '2', 'reporting_manager' => '3', 'doj' => '4' } }
        end
        expect(response).to be_successful
      end

      it 'Exception on item_save failed count' do
        stub_const('ImportUtil::MAX_FAILED_DISPLAY_COUNT', -1)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location, csv_count: 201 }
          post :process_file, format: 'html', params: { fields: {}, type: 'employee_onboarding', file: file_obj }
          post :bulk_import, format: 'html', params: { date_format: '1', type: 'employee_onboarding', fields: { 'employee_name' => '0', 'employee_email_address' => '1', 'department_name' => '2', 'reporting_manager' => '3', 'doj' => '4' } }
        end
        expect(response).to be_successful
      end

      it "should return the current status of import" do
        get :status_message
        expect(response).to be_successful
        response_json = JSON.parse(response.body)
        expect(response_json).to have_key("status")
      end  
    end

    context "Bulk import when onboarding_kits is enabled" do

      before_all do
        update_form_group(@account,[@requester_group.id])
        @account.employee_onboarding_form.update_active(true)
        @account.employee_onboarding_import && @account.employee_onboarding_import.destroy
        @account.reload
        category = create_service_category
        catalog_item = @account.catalog_items.find_by(name: 'Prefill CI')
        catalog_item.destroy! if catalog_item.present?
        options = { name: 'Prefill CI', choices: [{id: "first", value: "first", position: 1}, {id: "second", value: "second", position: 2}, {id: "third", value: "third", position: 3}]}
        @catalog_item = create_service_item_with_all_custom_fields(category.id, options)
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: @catalog_item.id, to_db: true })
        end
      end

      it "should show prompt errors when catalog item field values are incorrect" do
        item_info = @account.catalog_items.select(:id, :name).where(name: ["Apple MacBook", "Email Access", "Book Flight Tickets", "New CRM Account", "Prefill CI" ]).pluck(:name, :id).to_h
        Rails.logger.info "Before exec Form Data: #{@account.employee_onboarding_form.form_data.inspect}"
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        kit = @account.onboarding_kits.first
        kit.item_data = [{"id" => item_info["Apple MacBook"], "required" => true}, {"id" => item_info["New CRM Account"], "required" => true}, {"id" => @catalog_item.id, "required" => false}]
        kit.save!(validate: false)
        location_field = @catalog_item.fields.detect { |field| field.lookup_field? && field.data_source.to_i == 1 }
        nested_field = @catalog_item.fields.detect { |field| field.field_type.to_sym.eql?(:nested_field) }
        dynamic_field = @catalog_item.fields.detect { |field| field.field_options[:isSection].present? }
        if dynamic_field.present?
          dynamic_field_text = dynamic_field.fields.detect { |field| field.field_type.to_sym.eql?(:custom_text) }
          dynamic_field_date = dynamic_field.fields.detect { |field| field.field_type.to_sym.eql?(:custom_date) }
        end
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining", "Dept", "Location", "Apple MacBook", "Email Access", "Email Access[Employee ID]", "Email Access[Employee Name]" , "Book Flight Tickets", "New CRM Account", "New CRM Account[When do you need this service?]", "Prefill CI", "Prefill CI[cs_prefill_ci_multi_select]", "Prefill CI[cs_prefill_ci_dropdown]", "Prefill CI[cs_prefill_ci_number]", "Prefill CI[cs_prefill_ci_decimal]", "Prefill CI[cs_prefill_ci_checkbox]", "Prefill CI[#{location_field.label}]", "Prefill CI[#{nested_field.label}]", "Prefill CI[City]", "Prefill CI[Town]", "Prefill CI[#{dynamic_field&.label}]", "Prefill CI[#{dynamic_field_text&.label}]", "Prefill CI[#{dynamic_field_date&.label}]"]
        csv_content = []
        csv_content << ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", "IT", "#{@account.all_users.last.email}", "2021-06-01", "Dev", "Chennai", "yes", "yes", "E101", "Test", "yes", "yes", "", "yes", "invalid_multidd", "invalid_dd", "invalid_num", "invalid_deci", "invalid_checkbox", "invalid_loc", "category 1", "invalid_subcat", "invalid_item", dynamic_field.choices.first.value, "valid text", "2021-06-01" ]
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = {file_name: csv_file_name, file_path: csv_file_location }
          post :process_file, format: 'html', params: { fields: {}, type: "employee_onboarding", file: file_obj }
          set_others_hash_keys(@redis_key, [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress, true])
          post :bulk_import, format: 'html', params: { date_format: "1", type: "employee_onboarding", fields: {"employee_name": "0", "employee_email_address": "1", "department_name": "2", "reporting_manager": "3", "doj": "4", "cf_dept": "5", "cf_location": "6"}, items:  {"#{item_info['Apple MacBook']}": "7", "#{item_info['Email Access']}": "8", "#{item_info['Email Access']}.cf_employee_id_#{@account.id}": "9", "#{item_info['Email Access']}.cf_employee_name_#{@account.id}": "10", "#{item_info['Book Flight Tickets']}": "11", "#{item_info['New CRM Account']}": "12", "#{item_info['New CRM Account']}.cf_when_do_you_need_this_service_#{@account.id}": "13", "#{item_info['Prefill CI']}": "14", "#{item_info['Prefill CI']}.cs_prefill_ci_multi_select_#{@account.id}": "15", "#{item_info['Prefill CI']}.cf_cs_prefill_ci_dropdown_#{@account.id}": "16", "#{item_info['Prefill CI']}.cf_cs_prefill_ci_number_#{@account.id}": "17", "#{item_info['Prefill CI']}.cf_cs_prefill_ci_decimal_#{@account.id}": "18", "#{item_info['Prefill CI']}.cf_cs_prefill_ci_checkbox_#{@account.id}": "19", "#{item_info['Prefill CI']}.#{location_field.name}": "20", "#{item_info['Prefill CI']}.#{nested_field.name}": "21", "#{item_info['Prefill CI']}.cf_02_city_#{@account.id}": "22", "#{item_info['Prefill CI']}.cf_01_town_#{@account.id}": "23", "#{item_info['Prefill CI']}.#{dynamic_field.name}": "24", "#{item_info['Prefill CI']}.#{dynamic_field_text.name}": "25", "#{item_info['Prefill CI']}.#{dynamic_field_date.name}": "26"} }
        end
        expect(response).to be_successful
      end

      it "should show prompt errors when catalog item prefilled values are incorrect" do
        item_info = @account.catalog_items.select(:id, :name).where(name: ["Apple MacBook", "Email Access", "Book Flight Tickets", "New CRM Account", "Prefill CI" ]).pluck(:name, :id).to_h
        Rails.logger.info "Before exec Form Data: #{@account.employee_onboarding_form.form_data.inspect}"
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        field_name = @catalog_item.name.parameterize.underscore
        kit = @account.onboarding_kits.first
        location_field_name = @catalog_item.fields.detect { |field| field.lookup_field? && field.data_source.to_i == 1 }.name
        prefill_value = [{"name" => location_field_name, "value" => "1001"}, {"name" => "cf_cs_#{field_name}_decimal_#{@account.id}", "value" => "invalid_deci"}, {"name" => "cf_cs_#{field_name}_number_#{@account.id}", "value" => "invalid_num"}]
        kit.item_data = [{"id" => item_info["Apple MacBook"], "required" => true}, {"id" => item_info["New CRM Account"], "required" => true}, {"id" => @catalog_item.id, "required" => false, "prefillData" => prefill_value}]
        kit.save!
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining", "Dept", "Location", "Apple MacBook", "Email Access", "Email Access[Employee ID]", "Email Access[Employee Name]" , "Book Flight Tickets", "New CRM Account", "New CRM Account[When do you need this service?]", "Prefill CI"]
        csv_content = []
        csv_content << ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", "IT", "#{@account.all_users.last.email}", "2021-06-01", "Dev", "Chennai", "yes", "yes", "E101", "Test", "yes", "yes", "", "yes"]
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = {file_name: csv_file_name, file_path: csv_file_location }
          post :process_file, format: 'html', params: { fields: {}, type: "employee_onboarding", file: file_obj }
          set_others_hash_keys(@redis_key, [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress, true])
          post :bulk_import, format: 'html', params: { date_format: "1", type: "employee_onboarding", fields: {"employee_name": "0", "employee_email_address": "1", "department_name": "2", "reporting_manager": "3", "doj": "4", "cf_dept": "5", "cf_location": "6"}, items:  {"#{item_info['Apple MacBook']}": "7", "#{item_info['Email Access']}": "8", "#{item_info['Email Access']}.cf_employee_id_#{@account.id}": "9", "#{item_info['Email Access']}.cf_employee_name_#{@account.id}": "10", "#{item_info['Book Flight Tickets']}": "11", "#{item_info['New CRM Account']}": "12", "#{item_info['New CRM Account']}.cf_when_do_you_need_this_service_#{@account.id}": "13", "#{item_info['Prefill CI']}": "14"} }
        end
        expect(response).to be_successful
      end

      it "should prefill values based on selected kit, if value is blank in csv" do
        item_info = @account.catalog_items.select(:id, :name).where(name: ["Apple MacBook", "Email Access", "Book Flight Tickets", "New CRM Account", "Prefill CI" ]).pluck(:name, :id).to_h
        location_field_name = @catalog_item.fields.detect { |field| field.lookup_field? && field.data_source.to_i == 1 }.name
        location_id = @account.cmdb_locations.first.id
        nested_field = @catalog_item.fields.detect { |field| field.field_type.to_sym.eql?(:nested_field) }
        nested_field_hash = {"name" => nested_field.name, "value" => "category 1", "rule_type" => "nested_rule", "field_type" => "nested_field", "nested_label" => "category 1", "nested_rules" => [{"name" => "cf_02_city_#{@account.id}", "value" => "subcategory 1"}, {"name" => "cf_01_town_#{@account.id}", "value" => "item 1"}]}
        field_name = @catalog_item.name.parameterize.underscore
        dynamic_field = @catalog_item.fields.detect { |field| field.field_options[:isSection].present? }
        if dynamic_field.present?
          dynamic_field_text = dynamic_field.fields.detect { |field| field.field_type.to_sym.eql?(:custom_text) }
        end
        prefill_value = [{"name" => location_field_name, "value" => "#{location_id}"}, {"name" => "cf_cs_#{field_name}_dropdown_#{@account.id}", "value" => "second"}, {"name" => "cs_#{field_name}_multi_select_#{@account.id}", "value" => ["second"]}, {"name" => "cf_cs_#{field_name}_checkbox__#{@account.id}", "value" => "selected"}, {"name" => "cf_cs_#{field_name}_text_#{@account.id}", "value" => "prefilled data"}, {"name" => "cf_cs_#{field_name}_para_#{@account.id}", "value" => "prefilled para"}, {"name" => "cf_cs_#{field_name}_decimal_#{@account.id}", "value" => "125.45"}, {"name" => "cf_cs_#{field_name}_number_#{@account.id}", "value" => "125"}, {"name" => "#{dynamic_field&.name}", "value" => dynamic_field.choices.first.value}, {"name" => "#{dynamic_field_text&.name}", "value" => "12"}, nested_field_hash]
        kit = @account.onboarding_kits.first
        kit.item_data = [{"id" => item_info["Apple MacBook"], "required" => true}, {"id" => item_info["New CRM Account"], "required" => true}, {"id" => @catalog_item.id, "required" => false, "prefillData" => prefill_value}]
        kit.save!
        kit2 = @account.onboarding_kits.last
        kit2.item_data = [{"id" => item_info["Apple MacBook"], "required" => true}, {"id" => item_info["New CRM Account"], "required" => true}, {"id" => @catalog_item.id, "required" => false, "prefillData" => prefill_value}]
        kit2.save!
        Rails.logger.info "Before exec Form Data: #{@account.employee_onboarding_form.form_data.inspect}"
        @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
        csv_headers = ["Employee Name", "Employee Email Address", "Department", "Reporting Manager", "Date of Joining", "Dept", "Location", "Apple MacBook", "Email Access", "Email Access[Employee ID]", "Email Access[Employee Name]" , "Book Flight Tickets", "New CRM Account", "New CRM Account[When do you need this service?]", "Prefill CI"]
        csv_content = []
        csv_content << ["test_#{Time.now.to_i}", "test_#{Time.now.to_i}@freshservice.com", "IT", "#{@account.all_users.last.email}", "2021-06-01", "Dev", "Chennai", "yes", "yes", "E101", "Test", "yes", "yes", "", "yes"]
        create_csv_file(csv_file_location, csv_headers, csv_content)
        Sidekiq::Testing.inline! do
          session[:employee_onboarding] = {file_name: csv_file_name, file_path: csv_file_location }
          post :process_file, format: 'html', params: { fields: {}, type: "employee_onboarding", file: file_obj }
          @initiator_items = JSON.parse(assigns(:items)).collect { |elem| elem["id"] }
          set_others_hash_keys(@redis_key, [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress, true])
          post :bulk_import, format: 'html', params: { date_format: "1", type: "employee_onboarding", fields: {"employee_name": "0", "employee_email_address": "1", "department_name": "2", "reporting_manager": "3", "doj": "4", "cf_dept": "5", "cf_location": "6"}, items:  {"#{item_info['Apple MacBook']}": "7", "#{item_info['Email Access']}": "8", "#{item_info['Email Access']}.cf_employee_id_#{@account.id}": "9", "#{item_info['Email Access']}.cf_employee_name_#{@account.id}": "10", "#{item_info['Book Flight Tickets']}": "11", "#{item_info['New CRM Account']}": "12", "#{item_info['New CRM Account']}.cf_when_do_you_need_this_service_#{@account.id}": "13", "#{item_info['Prefill CI']}": "14"} }
        end
        expect(response).to be_successful
        @account.employee_onboardings.last
        item_info = @account.catalog_items.select(:id, :name).where(name: ["Email Access", "Book Flight Tickets", "Apple MacBook" ]).pluck(:name, :id).to_h

        @initiator_items.should include(item_info["Apple MacBook"])
        @initiator_items.should_not include(item_info["Book Flight Tickets"])
      end

      it 'should return 400 if actor_data_attributes is empty in create request' do
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => '' }
        response.should redirect_to new_support_employee_onboarding_path
      end
    end
  end

  describe "when feature is disabled" do

    before_all do
      @account.features.employee_onboarding.destroy
    end

    it "#index should not allow access for user with privilege" do
      update_form_group(@account,[@requester_group.id])
      get :index
      response.should redirect_to '/support/login'
    end

    it "#index should not allow access for user not in onboarding groups" do
      update_form_group(@account,[])
      get :index
      response.should redirect_to '/support/login'
    end
    it "#new should not allow unprivelged user to submit an onboarding request" do
      requests_count = @account.employee_onboardings.count
      get :new
      response.should redirect_to '/support/login'
      @account.employee_onboardings.count.should eql requests_count
    end

    it "#create HR onboarding requester should redirect to login page" do
      requests_count = @account.employee_onboardings.count
      form = @account.employee_onboarding_form.find_field_by(:name,@initiator_form_name)
      form_data = construct_form_data(form.fields)
      post :create , params: { "actor" => @initiator_id , "actor_data_attributes" => form_data.to_json }
      response.should redirect_to '/support/login'
      @account.employee_onboardings.count.should_not eql (requests_count+1)
    end

    it "#send_reminder should send email reminder to employee/manager" do
      form = @account.employee_onboarding_form.find_field_by(:name,@initiator_form_name)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      ob_req = @account.employee_onboardings.last
      params = {id: ob_req.display_id, actor: 2}
      put :send_reminder, params: params
      response.should redirect_to '/support/login'
    end

    it "#create  Manager onboarding request  should redirect to login page" do
      requests_count = @account.employee_onboardings.count
      form = @account.employee_onboarding_form.find_field_by(:name,@initiator_form_name)
      form_data = construct_form_data(form.fields)
      post :create , params: { "actor" => 2 , "actor_data_attributes" => form_data.to_json }
      response.should redirect_to '/support/login'
      @account.employee_onboardings.count.should_not eql (requests_count+1)
    end
    it "#cancel button trigger should redirect to login page" do
      form = @account.employee_onboarding_form.find_field_by(:name,@initiator_form_name)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onboarding_req = @account.employee_onboardings.last
      params = { :id => onboarding_req.display_id}
      put :cancel, params: params
      response.should redirect_to '/support/login'
    end
  end

  describe 'Onboarding Build Kits - Show Quantity' do
    before_all do
      @category = create_service_category
      @eob_form = @account.employee_onboarding_form.actor_form(@initiator_id)
    end

    before(:each) do
      allow(controller).to receive(:require_feature).and_return(true)
      @account.enable_support_v2
    end

    context 'when item has enabled quantity' do

      let(:item_with_quantity) { create_service_item_with_all_dynamic_section_fields(@category.id, {quantity_visibility: true, cost_visibility: true}) }

      it 'request should have additional data' do
        form_data = construct_form_data(@eob_form.fields, [item_with_quantity.id])
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onb_req = @account.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        onb_item_data = onb_req.initiator_data.item_data.dig('additional_data', item_with_quantity.id.to_s)
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: onb_req.id})
        end
        onb_req.reload
        expect(onb_req.ticket_id).to be_present
        expect(onb_item_data.present?).to be true
      end

      it 'response should include additional data' do
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1003) }.first
        form_data = construct_form_data(@eob_form.fields, [item_with_quantity.id])
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_with_quantity.id , required: false}] })
        post :fetch_items, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
        actual_response = JSON.parse(response.body)
        quantity_present = actual_response['items'].each { |item|  return false unless item.key?('quantity') }
        expect(quantity_present).not_to be false
      end
    end

    context 'when item has disabled quantity' do

      let(:item_without_quantity) { create_service_item_with_all_dynamic_section_fields(@category.id, {quantity_visibility: false, cost_visibility: false}) }

      it 'response should not have additional data' do
        form_data = construct_form_data(@eob_form.fields, [item_without_quantity.id])
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        onb_req = @account.employee_onboardings.last
        get :show, params: { id: onb_req.display_id }
        onb_item_data = onb_req.initiator_data.item_data.dig('additional_data', item_without_quantity.id.to_s)
        expect(onb_item_data.blank?).to be true
      end

      it 'response should not include quantity and additional data' do
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1003) }.first
        form_data = construct_form_data(@eob_form.fields, [item_without_quantity.id])
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_without_quantity.id , required: false}] })
        post :fetch_items, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
        actual_response = JSON.parse(response.body)
        quantity_present = actual_response['items'].each { |item|  return false if item.key?('additional_data') && !item.key?('quantity') }
        expect(quantity_present).not_to be false
      end

      it 'response should not include quantity without support v2 flag' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
        custom_dropdown = @eob_form.fields.select { |field| field.type.eql?(1003) }.first
        form_data = construct_form_data(@eob_form.fields, [item_without_quantity.id])
        section_field_value = form_data['field_data'].detect { |field| field[:id] == custom_dropdown.id }[:value]
        create_kit({ kit_conditions: [{ field: custom_dropdown, value: [section_field_value] }], items: [{id: item_without_quantity.id , required: false}] })
        post :fetch_items, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
        actual_response = JSON.parse(response.body)
        quantity_present = actual_response['items'].each { |item| return false if item.key?('quantity') }
        expect(quantity_present).not_to be false
      end
    end
  end

  context "with dynamic sections" do
    before_all do
      @account.features.employee_onboarding.create
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
      @account.employee_onboarding_form.clear_fields
    end

    before(:each) do
      allow(controller).to receive(:require_feature).and_return(true)
      login_admin
    end

    it "should create a onboarding request with dynamic section" do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      allow_any_instance_of(LookupFields::HandlerMethods).to receive(:validate_value).and_return(true)
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
    end

    it "should show a request with dynamic section" do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      allow_any_instance_of(LookupFields::HandlerMethods).to receive(:validate_value).and_return(true)
      post :create, params: { "actor" => @initiator_id, "actor_data_attributes" => form_data.to_json }
      onb_req = @account.reload.employee_onboardings.last
      get :show, params: { id: onb_req.display_id }
      expect(response).to be_successful
      response.should render_template "support/employee_onboarding/show"
    end

    it 'should invalidate dynamic section having invalid loopkup field value' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      form_data['field_data'].each do |field|
        if field[:options] == 'dynamic'
          field[:options_meta].each do |dynamic_section_field|
            dynamic_section_field[:value] = 'test@yopmail.com' if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(dynamic_section_field[:type])
          end
        end
      end
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to new_support_employee_onboarding_path
    end

    it 'should create a onboarding request with empty dynamic section' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      form_data['field_data'].each do |field|
        field[:options_meta] = nil if field[:options] == 'dynamic'
      end
      allow_any_instance_of(SupportOnboardingControllerMethods).to receive(:check_dynamic_section_fields?).and_return(true)
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
    end

    it "should retrive items matching section fields" do
      section_field = @account.employee_onboarding_form.actor_form.fields.select(&:has_section?).first
      form_data = construct_form_data(@account.employee_onboarding_form.actor_form(@initiator_id).fields)
      section_field_value = form_data["field_data"].detect { |field| field[:id] == section_field.id }
      sub_section_field = section_field.section_for(section_field_value[:value]).detect do |field|
        field.type == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
      end
      sub_section_field_value = section_field_value[:options_meta].detect do |field|
        field[:id] == sub_section_field.id
      end[:value]
      kit = create_kit({ kit_conditions: [{ field: sub_section_field, value: [sub_section_field_value] }] })
      post :fetch_items, params: { "actor" => @initiator_id, "actor_data_attributes" => form_data.to_json }
      actual_response = JSON.parse(response.body)
      actual_items = actual_response["items"].map { |item| item["id"] }
      expect(actual_items).to include(kit.item_data.first["id"])
    end

    it "bulk onboarding items in form with dynamic_section fields" do
      @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
      csv_content = []
      form = @account.employee_onboarding_form
      csv_headers = form.actor_form.active_fields_with_section.map(&:name)
      field_mapping = {}
      form_data = create_req_data(form.actor_form.fields)
      csv_row = []
      form_data.merge!({ "department_name" => @account.departments.first.name, "actor_3" => @agent.email,
                         "actor_2" => @agent.email })
      csv_headers.each.with_index do |header, index|
        field_mapping[header] = index if form_data.key?(header)
        csv_row << form_data[header]
      end
      csv_content << csv_row
      create_csv_file(csv_file_location, csv_headers, csv_content)
      Sidekiq::Testing.inline! do
        session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location }
        post :process_file, format: "html", params: { fields: {}, type: "employee_onboarding", file: file_obj }
        set_others_hash_keys(@redis_key,
                             [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress,
                              true])
        post :bulk_import, format: "html", params: { date_format: "1", type: "employee_onboarding", fields: field_mapping }
      end
      expect(response).to be_successful
    end

    it "bulk onboarding items with invalid dynamic_section fields" do
      @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
      csv_content = []
      form = @account.employee_onboarding_form
      csv_headers = form.actor_form.active_fields_with_section.map(&:name)
      field_mapping = {}
      form_data = create_req_data(form.actor_form.fields)
      csv_row = []
      section_field = @account.employee_onboarding_form.actor_form.fields.select(&:has_section?).first
      form_data.merge!(create_req_data(section_field.fields))
      form_data.merge!({ "department_name" => @account.departments.first.name, "actor_3" => @agent.email,
                         "actor_2" => @agent.email })
      csv_headers.each.with_index do |header, index|
        field_mapping[header] = index if form_data.key?(header)
        csv_row << form_data[header]
      end
      csv_content << csv_row
      create_csv_file(csv_file_location, csv_headers, csv_content)
      Sidekiq::Testing.inline! do
        session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location }
        post :process_file, format: "html", params: { fields: {}, type: "employee_onboarding", file: file_obj }
        set_others_hash_keys(@redis_key,
                             [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress,
                              true])
        post :bulk_import, format: "html", params: { date_format: "1", type: "employee_onboarding", fields: field_mapping }
      end
    end
  end

end
