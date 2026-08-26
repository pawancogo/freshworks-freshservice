# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

describe Support::OffboardingController do
  include TicketHelper
  include Itil::OthersRedis
  include Itil::RequesterGroupHelper
  include Catalog::ItemHelper
  include GroupHelper
  include OffboardingHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include WorkflowsHelper
  include Itil::CommonTicketMethods
  include WorkspaceTestHelper

  setup :activate_authlogic

  before_all do
    enable_offboarding_feature_and_flags
    @requester_group = add_requester_group(@account)
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
    @initiator_id = Offboarding::Constants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"

    @user = @agent.user

    build_form
    build_asset_form
    build_software_form

    delete_all_actors_with_forms
    create_v2_fields_and_actors
    create_offboarding_lookup_field

    @account.employee_offboarding_form.update_active(true)
  end
  before(:each) do
    log_in(@user)
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    @account.clear_offboarding_groups_from_cache
  end
  class TicketCreation
    include OffboardingTickets::OffboardingVisibleFieldsHelper
    include OffboardingTicketHelper
  end

  describe 'Offboarding data sanitisation' do
    it 'should sanitize_field html content' do
      test_object = Object.new.extend(SupportOffboardingControllerMethods)
      field_data = [{ id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 1001, label: 'dummy', value: '<html><body><b>test</b></body></html>' }]
      response = test_object.safe_send(:sanitize_field_data, field_data.map(&:stringify_keys))
      expect(response.first['value']).to eq('test')
    end

    it 'should sanitize_field xss content' do
      test_object = Object.new.extend(SupportOffboardingControllerMethods)
      field_data = [{ id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 1001, label: 'dummy', value: '<script>alert("testt")</script>' }]
      response = test_object.safe_send(:sanitize_field_data, field_data.map(&:stringify_keys))
      expect(response.first['value']).to eq('')
    end
  end

  describe 'when feature is enabled' do

    before_all do
      update_form_group(@account, [@agent_group.id], true)
      build_mail
      @account.employee_offboarding_form.clear_eof_groups
      @account.reload
    end
    before(:each) do
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      @account.employee_offboarding_form.update_active(true)
      allow(controller).to receive(:check_owner).and_return(true)
    end

    describe '#index' do
      it 'should allow access for user with privilege' do
        get :index
        expect(response).to be_successful
        response.should render_template 'support/offboarding/index'
      end

      it '#new should not allow unprivelged user to submit an offboarding request' do
        get :new
        expect(response).to have_http_status(:ok)
      end

      context 'when request format is json' do
        it 'responds with index json' do
          get :index, format: :json
          expect(parse_json(response).keys).to match_array(%w(offboarding_requests meta))
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe '#central payload' do
      context 'Offboarding Request Payload' do

        it 'should enqueue offboarding_request payload for create', :sidekiq_testing_inline do
          allow(controller).to receive(:current_user).and_return(@user)
          form = @account.employee_offboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          @test_offb_req = create_offboarding_request(form_data.to_json)
          4.times { expect(FsLogger.instance(:central)).to receive(:info) }
          @test_offb_req.safe_send(:push_to_central_v2)
          @test_offb_req.save
        end

        it 'should enqueue offboarding_request payload for update' do
          allow(controller).to receive(:current_user).and_return(@user)
          form = @account.employee_offboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          @test_offb_req = create_offboarding_request(form_data.to_json)
          Sidekiq::Testing.fake! do
            Sidekiq::Worker.clear_all
            @test_offb_req.safe_send(:push_to_central_v2)
            @test_offb_req.update(status: 2)
            job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial']
            expect( job.size == 2 )
          end
        end
      end

      context 'Offboarding form field Payload' do

        it 'should enqueue offboarding_form_field payload for create' do
          new_field_data = [] << get_field_eof
          formserv_create_field(existing_field_names, new_field_data)
          Sidekiq::Testing.fake! do
            Sidekiq::Worker.clear_all
            @account.employee_offboarding_form.save
            job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial']
            expect( job.size == 10 )
          end
        end

        it 'should enqueue offboarding_form_field payload for update' do
          new_field_data = [] << get_field_eof
          formserv_create_field(existing_field_names, new_field_data)
          Sidekiq::Testing.fake! do
            Sidekiq::Worker.clear_all
            @account.employee_offboarding_form.save
            Sidekiq::Worker.clear_all
            form = @account.employee_offboarding_form
            form.fields.last.label = 'test'
            form.save
            job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial']
            expect( job.size == 10 )
          end
        end

        it 'should enqueue offboarding_form_field payload for destroy' do
          new_field_data = [] << get_field_eof
          formserv_create_field(existing_field_names, new_field_data)
          Sidekiq::Testing.fake! do
            Sidekiq::Worker.clear_all
            @account.employee_offboarding_form.save
            Sidekiq::Worker.clear_all
            form = @account.employee_offboarding_form
            form.fields.last.deleted = true
            form.save
            job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial']
            expect( job.size == 10 )
          end
        end
      end
    end

    describe '#offboarding assets and software apis' do
      routes { Offboarding::Engine.routes }

      it '#fetch assets associated to user' do
        user = @account.users.last
        [create_assets(user), create_assets(user)]
        filter_payload = '{"filter_name":"unsaved_view","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":true,
                              "data_hash":"[{\\"condition\\":\\"user_id\\",\\"operator\\":\\"is_in\\",\\"ff_name\\":\\"default\\",\\"value\\":\\"' + user.id.to_s + '\\"}]"}'
        post :assets, params: { "filter_params": filter_payload }, format: :json
        expect(response).to be_successful
        response.body.should_not be_nil
      end

      it '#fetch softwares associated to user' do
        user = @account.users.last
        [create_softwares(user), create_softwares(user)]
        get :softwares, params: { 'user_id': user.id.to_s }, format: :json
        expect(response).to be_successful
        response.body.should_not be_nil
      end

      it '#fetch softwares associated to user fails without user information' do
        user = @account.users.last
        [create_softwares(user), create_softwares(user)]
        get :softwares
        expect(response).not_to be_successful
      end
    end

    it 'initiator should be allowed to submit an offboarding request' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'initiator should not be allowed to submit an offboarding request with invalid form data' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      if form_data['field_data'].is_a?(Array)
        form_data['field_data'].each do |item|
          item[:value] = 2 if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
        end
      end
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to new_support_offboarding_path
    end

    it 'initiator should not be allowed to submit an offboarding request with invalid form data having email lookup field with text emailId' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      if form_data['field_data'].is_a?(Array)
        form_data['field_data'].each do |item|
          item[:value] = 'test@yopmail.com' if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
        end
      end
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to new_support_offboarding_path
    end

    it 'initiator should not be allowed to submit an offboarding request with invalid form data with multiselect field having integer lookupIds instead of string lookupIds' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      if form_data['field_data'].is_a?(Array)
        form_data['field_data'].each do |item|
          item[:value] = [2, 3, 4] if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
        end
      end
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to new_support_offboarding_path
    end

    it 'should throw exception when initiator submits an offboarding request with empty field data' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      form_data['field_data'] = nil
      post :create , params: { 'actor': @initiator_id , 'actor_data_attributes': form_data.to_json }
      expect(response.status).to eq(204)
      assert_includes(response.message, 'No Content')
    end

    it 'initiator should not be allowed to submit an offboarding request and should throw exception' do
      allow_any_instance_of(Support::OffboardingController).to receive(:save).and_return(false)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      expect(response.status).to be 302
    end

    it '#create offboarding request fails' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:save).and_return(false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.status.should eql(302)
    end

    it 'should send offboarding stakeholder email invite' do
      params = {
        subject: '{{cf_employee_name}} - Employee Offboarding Request',
        to_email: @agent.email,
        from_email: @agent.email,
        initiator_email: @agent.email,
        body: 'Please approve the offboarding requests'
      }
      obj = Offboarding::StakeholderNotifier.new()
      obj.send_invite(params)
      expect(response).to be_successful
    end

    it 'should send offboarding delegatee email invite' do
      params = {
        subject: '{{cf_employee_name}} - Employee Offboarding Request',
        to_email: @agent.email,
        from_email: @agent.email,
        initiator_email: @agent.email,
        body: 'Please approve the offboarding requests'
      }
      obj = Offboarding::StakeholderNotifier.new()
      obj.send_delegatee_invite(params, User.current.id, {actor: 1})
      expect(response).to be_successful
    end

    it 'send reminder to the stake_holders on submit of an offboarding request' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
        # during create reminder email must be scheduled for second stakeholder
        expect(Scheduler::ApprovalReminder.jobs.count).to be_eql(1)
        @account.offboarding_requests.count.should be_eql requests_count + 1
      end
    end

    it '#remove reminder if cancel button is triggered' do
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offboarding_req = @account.reload.offboarding_requests.last
      params = { id: offboarding_req.display_id}
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        put :cancel, params: params
        offboarding_req.reload
        offboarding_req.status.should be_eql(2)
        # during cancel, reminder email must be removed from schedule for second stakeholder
        expect(Scheduler::ApprovalReminder.jobs.count).to be_eql(1)
        response.should redirect_to support_offboarding_index_path
      end
    end

    it 'Initiator should allowed to submit an offboarding request with Dependent Fields' do
      requests_count = @account.offboarding_requests.count
      existing_field_names = load_actor_form.fields.collect { |f| f.name }
      formserv_create_field(existing_field_names , [get_field_eof({type: :nested_field})])
      @account.reload
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'Initiator should be able to view created offboarding request with Dependent Fields' do
      allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.offboarding_requests.last
      get :show, params: { id: offb_req.display_id }
      expect(response).to be_successful
      response.should render_template 'support/offboarding/show'
    end

    it 'should be able to view cancelled offboarding requests' do
      begin
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        offb_req = @account.offboarding_requests.last
        offb_req.status = FormService::EmpOnboardingConstants::STATUS[:cancelled]
        offb_req.save(validate: false)
        get :show, params: { id: offb_req.display_id }
        response.status.should eql(302)
      ensure
        offb_req.destroy
      end
    end

    it 'should be able to view in progress offboarding requests' do
      begin
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        offb_req = @account.offboarding_requests.last
        offb_req.status = FormService::EmpOnboardingConstants::STATUS[:in_progress]
        offb_req.save(validate: false)
        get :show, params: { id: offb_req.display_id }
        response.status.should eql(302)
      ensure
        offb_req.destroy
      end
    end

    it 'should call submit response' do
      begin
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        ob_req = @account.offboarding_requests.last
        form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
        form_data = construct_form_data(form.fields)
        put :submit_response, params: {'id' => ob_req.display_id, 'actor_data_attributes' => form_data.to_json }
        response.status.should eql(302)
      ensure
        ob_req.destroy
      end
    end

    it 'should not call submit response' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      allow_any_instance_of(Support::OffboardingController).to receive(:handle_response).and_return(false)
      ob_req = Offboarding::OffboardingRequest.last
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      put :submit_response, params: {'id' => ob_req.display_id, 'actor_data_attributes' => form_data.to_json }
      response.status.should eql(302)
    end

    it 'should update the offboarding requests by fetching last request' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      ofb_req = @account.offboarding_requests.last
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        post :update , params: { 'id' => ofb_req.display_id , 'actor_data_attributes' => form_data.to_json }
        response.status.should eql(302)
      end
    end

    it 'update offboarding request fails' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      ob_req = @account.offboarding_requests.last
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:save).and_return(false)
      post :update , params: { 'id' => ob_req.display_id , 'actor_data_attributes' => form_data.to_json }
      response.status.should eql(204)
    end

    it 'should show a request with custom_auto_complete field' do
      begin
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        offb_req = @account.offboarding_requests.last
        field_data = offb_req.initiator_data.field_data[0].dup
        field_data['type'] = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete]
        field_data['name'] = 'department_name'
        field_data['value'] = @account.departments.first.id
        all_field_data = offb_req.initiator_data.field_data << field_data
        offb_req.initiator_data.update({field_data: all_field_data})
        get :show, params: { id: offb_req.display_id }
        expect(response).to be_successful
        response.should render_template 'support/offboarding/show'
      ensure
        offb_req.destroy
      end
    end

    it '#offboarding requests associated with deleted tickets should not be listed in the index page' do
      ticket = @account.tickets.first
      ticket.update({deleted: true})
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.offboarding_requests.last
      get :fetch_requests, params: { category: 'in_progress' }
      assigns['offboarding_requests'].map(&:id).should_not include(offb_req.id)
      ticket.update({deleted: false})
    end

    it 'OffboardingRequest should be assigned display id through redis update' do
      ob_key = Redis::RedisKeys.key(:offboarding_request_display_id, @account.id)
      req_display_id = RedisDisplayId.get(ob_key).to_i
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      @account.reload.offboarding_requests.last.display_id.should eql(req_display_id + 1)
      RedisDisplayId.get(ob_key).to_i.should eql(req_display_id + 1)
    end

    it '#send_reminder should send email reminder to employee/manager' do
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
      allow(controller).to receive(:check_owner).and_return(true)
      @account.employee_offboarding_form.update_active(true)
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.reload.offboarding_requests.last
      put :send_reminder, params: {id: offb_req.display_id, actor: 2 }
      result = JSON.parse(response.body)['message']
      result.should eql('Reminder was sent via email successfully')
    end

    it '#cancel button is triggered' do
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offboarding_req = @account.reload.offboarding_requests.last
      params = { id: offboarding_req.display_id}
      put :cancel, params: params
      offboarding_req.reload
      offboarding_req.status.should eql(2)
      response.should redirect_to support_offboarding_index_path
    end

    it '#offboarding request cancel fails' do
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offboarding_req = @account.reload.offboarding_requests.last
      params = { id: offboarding_req.display_id}
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:save).and_return(false)
      put :cancel, params: params
      offboarding_req.reload
      offboarding_req.status.should_not eql(2)
      response.should redirect_to support_offboarding_index_path
    end

    it '#on creating offboarding request email invitation should be send to employee/manager' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        response.should redirect_to support_offboarding_path(@account.reload.offboarding_requests.last)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect( job.size == 1 )
        job[0]['args'][0]['performable'].should include('send_invite')
      end
    end

    it '#on creating offboarding request email invitation should be send to employee/manager and delegetee when emp_onb_ofb_delegation flag is true' do
      @account.employee_offboarding_form.update_active(true)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      actor_2_value = form_data['field_data'].find { |i| i[:name] == 'actor_2' }[:value].to_i
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.build(:delegations, id: '', user_id: actor_2_value, delegatee_id: delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 10.days).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
      delegation.save
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        response.should redirect_to support_offboarding_path(@account.reload.offboarding_requests.last)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect( job.size == 2 )
        job[1]['args'][0]['performable'].should include('send_delegatee_invite')
      end
    ensure
      delegatee&.destroy
      delegation&.destroy
    end

    it '#on creating offboarding request email invitation should be send to employee/manager and not to delegetee when emp_onb_ofb_delegation flag is not present but delegation is not present for the actor' do
      @account.employee_offboarding_form.update_active(true)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        response.should redirect_to support_offboarding_path(@account.reload.offboarding_requests.last)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect( job.size == 1 )
        job[0]['args'][0]['performable'].should include('send_invite')
      end
    end

    it '#on creating offboarding request email invitation should be send to employee/manager and not to delegetee when emp_onb_ofb_delegation flag is not present' do
      @account.employee_offboarding_form.update_active(true)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        response.should redirect_to support_offboarding_path(@account.reload.offboarding_requests.last)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect( job.size == 1 )
        job[0]['args'][0]['performable'].should include('send_invite')
      end
    end

    it 'should return stakeholders_info' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        value = form_data['field_data'].find { |field| field[:name] == 'actor_2' }&.dig(:value)
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.first[:user_details][:id].to_s).should eql value
      end
    end

    it 'should not return stakeholders_info if awaiting_status is false' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:awaiting_status?).and_return(false)
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.count).should be 0
      end
    end

    it 'should not return stakeholders_info when request_data is empty' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:request_data).and_return({}))
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.count).should be 0
      end
    end

    it 'should not return stakeholders_info when form_filled is true for actor_2' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:form_filled?).with(2).and_return(true))
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.count).should be 0
      end
    end

    it 'handling stakeholders_info when fetch_actor_details retruns nil' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        actors_hash = @account.offboarding_asset_form.actors.map { |actor| [actor[:id], actor[:name]] }.to_h
        user_name = actors_hash[2]
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:filled_actor_data).with(1).and_return(nil))
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:filled_actor_data).with(2).and_return(nil))
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.first[:user_details][:id]).should be_nil
        (stakeholders_info.first[:user_details][:name]).should eql user_name
      end
    end

    it 'handling safe checks for fetch_actor_details' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        offb_req = @account.offboarding_requests.last
        actors_hash = @account.offboarding_asset_form.actors.map { |actor| [actor[:id], actor[:name]] }.to_h
        actor_offboarding_data = Offboarding::OffboardingData.find_by(actor_id: 1, requestable_id: offb_req.id)
        user_name = actors_hash[2]
        offb_req.safe_send(:fetch_actor_details, 1, actor_offboarding_data, user_name)
      end
    end

    it 'handling safe checks and return requester details for fetch_actor_details' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        offb_req = @account.offboarding_requests.last
        actors_hash = @account.offboarding_asset_form.actors.map { |actor| [actor[:id], actor[:name]] }.to_h
        actor_offboarding_data = Offboarding::OffboardingData.find_by(actor_id: 1, requestable_id: offb_req.id)
        user_name = actors_hash[2]
        offb_req.safe_send(:fetch_actor_details, 5, actor_offboarding_data, user_name)
      end
    end

    it 'handling safe checks and return nil for fetch_actor_details' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        offb_req = @account.offboarding_requests.last
        offb_req.requester_id = 0
        offb_req.save!
        actors_hash = @account.offboarding_asset_form.actors.map { |actor| [actor[:id], actor[:name]] }.to_h
        actor_offboarding_data = Offboarding::OffboardingData.find_by(actor_id: 1, requestable_id: offb_req.id)
        user_name = actors_hash[2]
        offb_req.safe_send(:fetch_actor_details, 5, actor_offboarding_data, user_name)
      end
    end

    it 'should retrun delegatee in stakeholders_info when deleagtee is present' do
      @account.employee_offboarding_form.update_active(true)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      actor_2_value = form_data['field_data'].find { |i| i[:name] == 'actor_2' }[:value].to_i
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.build(:delegations, id: '', user_id: actor_2_value, delegatee_id: delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 10.days).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
      delegation.save
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        stakeholders_info = @account.reload.offboarding_requests.last.stakeholders_info
        (stakeholders_info.first[:delegatee_details][:id]).should be @account.reload.offboarding_requests.last.request_data[:actors]['2']['delegatee_id']
      end
    ensure
      delegatee&.destroy
      delegation&.destroy
    end

    it 'should return fetch_request_fields' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        fetch_request_fields = @account.reload.offboarding_requests.last.fetch_request_fields
        (fetch_request_fields.count).should eql(form_data['field_data'].count - 1)
      end
    end

    it 'should not return fetch_request_fields if filled_actor_data is blank' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:filled_actor_data).with(1).and_return(nil))
        fetch_request_fields = @account.reload.offboarding_requests.last.fetch_request_fields
        fetch_request_fields.should be {}
      end
    end

    context 'when dropdown or multiselect dropdown field is blank' do
      it 'fetch_request_fields should return nil' do
        @account.employee_offboarding_form.update_active(true)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          form = @account.employee_offboarding_form.actor_form(@initiator_id)
          form_data = construct_form_data(form.fields)
          lookup_counter = 0
          if form_data['field_data'].is_a?(Array)
            form_data['field_data'].each do |item|
              if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(item[:type])
                item[:value] = nil
                lookup_counter += 1
              end
            end
          end
          post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
          fetch_request_fields = @account.reload.offboarding_requests.last.fetch_request_fields
          (fetch_request_fields.count).should eql(form_data['field_data'].count - lookup_counter)
        end
      end
    end

    it '#on viewing cancelled offboarding request should redirect to index path' do
      allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?).and_return(true))
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offboarding_req = @account.reload.offboarding_requests.last
      get :show, params: { id: offboarding_req.display_id }
      expect(response).to be_successful
    end

    it '#on disabling feature new offboarding requests cannot be created' do
      @account.employee_offboarding_form.update_active(false)
      get :new
      response.should redirect_to support_offboarding_index_path
    end

    it 'should liquidify offboarding request with valid actor data' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        offboarding_request_drop = @account.reload.offboarding_requests.last.to_liquid
        @account.reload.offboarding_requests.last.filled_actor_data(@initiator_id).field_data.each do |field_data|
          offboarding_request_drop.before_method(field_data['name']) if field_data['name'].gsub('actor_', '').to_i != 0
        end
      end
    end

    it 'should liquidify offboarding request with invalid actor data' do
      @account.employee_offboarding_form.update_active(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        post :create , params: { "actor": @initiator_id , "actor_data_attributes": form_data.to_json }
        offboarding_request_drop = @account.reload.offboarding_requests.last.to_liquid
        @account.reload.offboarding_requests.last.filled_actor_data(@initiator_id).field_data.each do |field_data|
          offboarding_request_drop.before_method(field_data['name']) if field_data['name'].gsub('actor_', '').to_i == 0
        end
      end
    end

    context 'Eof super admin', :sidekiq_testing_disable do
     before(:each) do
       login_admin
       @account.make_current
     end

     it 'index should display the filter for request Initiatied by' do
       get :index
       expect(response).to be_successful
       response.body.should =~ /Requests Initiatied By/
     end

     it 'index should not display the filter for request Initiatied by if we login as Agent' do
       log_in(@user)
       get :index
       expect(response).to be_successful
       response.body.should_not =~ /Requests Initiatied By/
     end

     it 'should fetch all the requesters request in Awaiting info state' do
       begin
         allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
         @actor_id = @initiator_id
         form = @account.employee_offboarding_form.actor_form(@initiator_id)
         form_data = construct_form_data(form.fields)
         create_offboarding_request(form_data.to_json)
         @user = login_admin
         create_offboarding_request(form_data.to_json)
         get :fetch_requests, params: { category: 'awaiting', eof_created_by: Offboarding::Constants::CREATED_BY_ALL }
         expect(response).to be_successful
         requests_array = @account.reload.offboarding_requests.last(2).map(&:id)
         expect((requests_array - (assigns['offboarding_requests'].map(&:id))).blank?).to be true
         get :fetch_requests, params: { category: 'awaiting', eof_created_by: Offboarding::Constants::CREATED_BY_ME }
         expect(response).to be_successful
         expect((assigns['offboarding_requests'].map(&:requester_id) - [@user.id]).blank?).to be true
       ensure
         @user = @agent
       end
     end

     it 'should fetch request if one of the requests field_data is empty' do
       begin
         allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
         @actor_id = @initiator_id
         form = @account.employee_offboarding_form.actor_form(@initiator_id)
         form_data = construct_form_data(form.fields)
         create_offboarding_request(form_data.to_json)
         @user = login_admin
         empty_form_data = construct_form_data([])
         create_offboarding_request(empty_form_data.to_json)
         get :fetch_requests, params: {eof_created_by: Offboarding::Constants::CREATED_BY_ALL }
         expect(response).to be_successful
       ensure
         @user = @agent
       end
     end

     it 'should fetch request if one of the lookup field value is nil' do
       begin
         allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/support/offboarding')
         @actor_id = @initiator_id
         form = @account.employee_offboarding_form.actor_form(@initiator_id)
         form_data = construct_form_data(form.fields)
         @user = login_admin
         create_offboarding_request(form_data.to_json)
         test_req = @account.offboarding_requests.last
         test_req.stakeholder_actor_data(@initiator_id).field_data.select { |r| r['id'].eql?(form.active_fields[3].id) }.first['value'] = nil
         test_req.save
         get :fetch_requests, params: {eof_created_by: Offboarding::Constants::CREATED_BY_ALL }
         expect(response).to be_successful
       ensure
         @user = @agent
       end
     end

     it 'Should not show the particular request to the agent when it is not belong to him' do
       begin
         allow(controller).to receive(:check_owner).and_call_original
         @user = @agent
         form = @account.employee_offboarding_form.actor_form(@initiator_id)
         form_data = construct_form_data(form.fields)
         create_offboarding_request(form_data.to_json)
         @user = User.find(@requester_group.requester_group_mappings.first.requester_id)
         log_in(@user)
         offboarding_req = @account.reload.offboarding_requests.last
         get :show, params: { id: offboarding_req.display_id }
         response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
       end
     end
   end
  end

  describe 'when feature is disabled' do

    before_all do
      @account.features.offboarding.destroy
    end

    it '#index should not allow access for user with privilege' do
      update_form_group(@account, [@agent_group.id], true)
      get :index
      response.should redirect_to '/support/login'
    end

    it '#index should not allow access for user not in offboarding groups' do
      update_form_group(@account, [])
      get :index
      response.should redirect_to '/support/login'
    end
    it '#new should not allow unprivelged user to submit an offboarding request' do
      requests_count = @account.offboarding_requests.count
      get :new
      response.should redirect_to '/support/login'
      @account.offboarding_requests.count.should eql requests_count
    end

    it '#create HR offboarding requester should redirect to login page' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to '/support/login'
      @account.offboarding_requests.count.should_not eql(requests_count + 1)
    end

    it '#send_reminder should send email reminder to employee/manager' do
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      ob_req = @account.offboarding_requests.last
      params = {id: ob_req.display_id, actor: 2}
      put :send_reminder, params: params
      response.should redirect_to '/support/login'
    end

    it '#create  Manager offboarding request  should redirect to login page' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => 2 , 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to '/support/login'
      @account.offboarding_requests.count.should_not eql(requests_count + 1)
    end
    it '#cancel button trigger should redirect to login page' do
      form = @account.employee_offboarding_form.find_field_by(:name, @initiator_form_name)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offboarding_req = @account.offboarding_requests.last
      params = { id: offboarding_req.display_id}
      put :cancel, params: params
      response.should redirect_to '/support/login'
    end
  end

  context 'with dynamic sections' do
    before_all do
      enable_offboarding_feature_and_flags
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
      @account.employee_offboarding_form.clear_fields
    end

    before(:each) do
      allow(controller).to receive(:require_feature).and_return(true)
      login_admin
    end

    it 'should create a offboarding request with dynamic section' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
    end

    it 'should validate dynamic section having valid loopkup field value' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      lookup_field = form_data['field_data'].find do |field|
        [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
         ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field[:type])
      end
      dynamic_field = form_data['field_data'].find { |field| field[:options] == 'dynamic' }
      if lookup_field && dynamic_field
        dynamic_field[:options_meta] << lookup_field.dup
        form_data['field_data'].delete(lookup_field)
      end

      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
      get :index, format: :json
      expect(parse_json(response).keys).to match_array(%w(offboarding_requests meta))
      expect(response).to have_http_status(:ok)
    end

    it 'should invalidate dynamic section having invalid loopkup field value' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      lookup_field = form_data['field_data'].find do |field|
        [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
         ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field[:type])
      end
      dynamic_field = form_data['field_data'].find { |field| field[:options] == 'dynamic' }
      if lookup_field && dynamic_field
        nested_lookup = lookup_field.dup
        nested_lookup[:value] = 'test@yopmail.com'
        dynamic_field[:options_meta] << nested_lookup
        form_data['field_data'].delete(lookup_field)
      end
      dynamic_field = form_data['field_data'].select { |field| field[:options] == 'dynamic' }
      form_data['field_data'].reject! { |field| field[:options] == 'dynamic' }
      form_data['field_data'] = dynamic_field + form_data['field_data']
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to new_support_offboarding_path
    end

    it 'should create a offboarding request with empty dynamic section' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      form_data['field_data'].each do |field|
        field[:options_meta] = nil if field[:options] == 'dynamic'
      end
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:check_dynamic_section_fields?).and_return(true)
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
    end

  end

  describe 'Test worker for offboarding' do

    before_all do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @requester_group = add_requester_group(@account)
      @agent_group = create_group(@account, {name:  Faker::Name.name})
      @agent = get_admin
      @initiator_id = Offboarding::Constants::INITIATOR
      @initiator_form_name = "actor_#{@initiator_id}"
      build_form
      build_asset_form
      build_software_form
      create_templates if @account.offboarding_templates.blank?
      update_form_group(@account, [@agent_group.id], true)
      build_mail
      @account.employee_offboarding_form.clear_eof_groups
      @account.reload
      delete_all_actors_with_forms(@account.employee_offboarding_form)
      create_v2_fields_and_actors
      @account.employee_offboarding_form.update_active(true)
    end

    before(:each) do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      @account.clear_offboarding_groups_from_cache
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      @account.employee_offboarding_form.update_active(true)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(@account.users.last.id)
    end

    it 'should get details of the second stakeholder' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      asset_form = Account.current.offboarding_asset_form
      @account.clear_offboarding_actors_from_cache(asset_form.reload)
      form_data = construct_form_data(actor_form.fields, asset_form.fields)
      form = @account.employee_offboarding_form
      visible_initiator_fields = form.form_data[:fields].keys.map { |f| f.split('.')[1] }
      allow_any_instance_of(Offboarding::AssetForm).to receive(:actors_from_cache).and_return(asset_form.form_data[:actors])
      allow_any_instance_of(Offboarding::AssetForm).to receive(:actors).and_return(asset_form.form_data[:actors])
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:visible_fields).and_return(visible_initiator_fields)
      @offboarding_request = @account.offboarding_requests.last || create_offboarding_request(form_data.to_json)
      params = {id: @offboarding_request.display_id, actor: 2}
      get :get_details, params: params
      response.status.should eql(200)
    ensure
      asset_form.form_data[:actors].last[:visible_initiator_fields] = []
      asset_form.save!(validate: false)
    end

    it 'initiator form submit an offboarding request trigger worker' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket?).and_return(false)
      count = related_tickets_count([], @account.tickets.find(@account.offboarding_requests.last.ticket_id))
      count.should eql(0) # no parent, predecessor or sucessor ticket to parent ticket
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
      @account.offboarding_requests.count.should eql(requests_count + 1)
      @account.offboarding_requests.last.ticket_id.should_not be_nil
    end

    it 'Handling show when request is on closed state and ticket is deleted from archived' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      offb_req = @account.reload.offboarding_requests.last
      Helpdesk::Ticket.find_by(id: offb_req.reload.ticket_id).destroy
      offb_req.status = Offboarding::Constants::STATUS[:closed]
      offb_req.save!
      @controller.instance_variable_set(:@offboarding_request, @account.reload.offboarding_requests.last)
      get :show, params: { id: @account.reload.offboarding_requests.last.display_id }
      response.should redirect_to support_offboarding_index_path
      response.status.should eql(302)
    ensure
      @controller.remove_instance_variable(:@offboarding_request)
    end

    it 'Handling show when request is in_progress state' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      offb_req = @account.reload.offboarding_requests.last
      offb_req.status = 3
      offb_req.save!
      @controller.instance_variable_set(:@offboarding_request, @account.reload.offboarding_requests.last)
      get :show, params: { id: @account.reload.offboarding_requests.last.display_id }
      @account.offboarding_requests.count.should eql(requests_count + 1)
      @account.offboarding_requests.last.ticket_id.should_not be_nil
      response.status.should eql(302)
    ensure
      @controller.remove_instance_variable(:@offboarding_request)
    end

    it 'On wrong offboarding request id is passed to ticket worker' do
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: 5})
      end
      @account.offboarding_requests.count.should eql(0)
    end

    it 'On employee email is passed nil to ticket worker' do
      requests_count = @account.offboarding_requests.count
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(nil)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      @account.offboarding_requests.count.should eql(requests_count + 1)
      @account.offboarding_requests.last.ticket_id.should_not be_nil
    end

    it 'On ticket worker is enqueued without software feature' do
      begin
        requests_count = @account.offboarding_requests.count
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        log_in(@agent)
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        @account.remove_feature(FeatureConstants::CMDB)
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        end
        @account.offboarding_requests.count.should eql(requests_count + 1)
      ensure
        @account.add_feature(FeatureConstants::CMDB) unless @account.features_included?(FeatureConstants::CMDB)
      end
    end

    it 'When account date_format is US it should resolve subject placeholders and create ticket' do
      account_additional_settings = @account.account_additional_settings
      account_additional_settings.date_format = 2
      account_additional_settings.save

      parent_template = off_parent_template || create_offboarding_template({}, true)
      parent_template.name = "#{@parent_template.name} {{doj}}"
      parent_template.template_data[:custom_data].merge!(subject: parent_template.name)
      parent_template.save!

      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      date_val = Time.zone.parse('2024-09-20')
      date_time_val = { value_date: date_val.strftime('%F') , value_time: date_val.strftime('%T'), value: date_val.strftime('%F')}
      form_data = construct_form_data(form.fields, nil,  nil, { custom_date_time: date_time_val })
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      offboarding_req = @account.offboarding_requests.last

      expect(offboarding_req.request_title).to be_present
      expect(offboarding_req.request_title.include?('09-20-2024')).to be(true)
      expect(offboarding_req.ticket.subject.include?('09-20-2024')).to be(true)
    end

    it 'When request has bo lookup it should resolve subject placeholders with bo lookup and create ticket' do
      parent_template = off_parent_template || create_offboarding_template({}, true)
      parent_template.name = "#{@parent_template.name} {{department_name}}"
      parent_template.template_data[:custom_data][:subject] = parent_template.name
      parent_template.save!

      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      department_value = form_data['field_data'].find { |x| x[:name].eql?('department_name') }[:value]
      department_name = account.departments.find(department_value.to_i).name
      Sidekiq::Testing.inline! do
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      end
      offboarding_req = @account.offboarding_requests.last

      expect(offboarding_req.request_title).to be_present
      expect(offboarding_req.request_title.include?(department_name)).to be(true)
      expect(offboarding_req.ticket.subject.include?(department_name)).to be(true)
    end

    it 'fetching count of closed Offboarding child Tickets ' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      @agent = get_admin
      log_in(@agent)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket?).and_return(false)
      closed_child_tickets_count = @account.tickets.find(@account.offboarding_requests.last.ticket_id).closed_child_tickets_count
      closed_child_tickets_count.should be_eql 0
      @account.offboarding_requests.last.ticket_id.should_not be_nil
    end

    it 'Initiator Dependent Fields submit offboarding request trigger worker ' do
      requests_count = @account.offboarding_requests.count
      existing_field_names = load_actor_form.fields.collect { |f| f.name }
      formserv_create_field(existing_field_names , [get_field_eof({type: :nested_field})])
      @account.reload
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket?).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:minor_ticket?).and_return(true)
      count = related_tickets_count([], @account.tickets.find(@account.offboarding_requests.last.ticket_id))
      count.should eql(1) # considering current ticket as child ticket should have 1 parent ticket
      response.should redirect_to support_offboarding_path(@account.offboarding_requests.last)
      @account.offboarding_requests.count.should eql(requests_count + 1)
      @account.offboarding_requests.last.ticket_id.should_not be_nil
    end

    it 'should not create asset ticket, software ticket, and other software ticket' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      total_count = child_ticket_ids.count
      (total_count > 1).should be true
      (total_count + TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.count).should eql(@account.offboarding_templates.count - 3)
    end

    it 'should create asset ticket based on the flag' do
      user = @account.users.last
      [create_assets(user), create_assets(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      asset_form = @account.offboarding_asset_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, asset_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:asset_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(asset_data: nil)&.last&.requestable_id).should be true
      TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id).count.should eql(OffboardingHelper::DEFAULT_NESTED_LVL_TEMPLATES_COUNT)
    end

    describe 'get_asset_data method' do
      let(:obj) { TicketCreation.new }
      let(:check_list_entry) { double('CheckListEntry', id: 123, asset_template?: false) }
      let(:ticket_group_id) { 'group_1' }

      before do
        obj.instance_variable_set(:@mapped_assets_form_data, mapped_assets_form_data)
        obj.instance_variable_set(:@asset_visible_data, asset_visible_data)
        obj.instance_variable_set(:@offboarding_request, offboarding_request)
      end

      context 'when ticket_group_id is present' do
        let(:mapped_assets_form_data) { { 123 => { 'group_1' => { 'asset_field' => 'value' } } } }
        let(:asset_visible_data) { {} }
        let(:offboarding_request) { double('OffboardingRequest', asset_enabled?: false) }

        it 'should return asset data for specific group' do
          result = obj.get_asset_data(check_list_entry, ticket_group_id)
          expect(result).to eq({ assets_form_data: { 'asset_field' => 'value' } })
        end
      end

      context 'when ticket_group_id is nil and group "0" exists' do
        let(:mapped_assets_form_data) { { 123 => { '0' => { 'common_field' => 'common_value' } } } }
        let(:asset_visible_data) { {} }
        let(:offboarding_request) { double('OffboardingRequest', asset_enabled?: false) }

        it 'should return asset data for group "0"' do
          result = obj.get_asset_data(check_list_entry, nil)
          expect(result).to eq({ assets_form_data: { 'common_field' => 'common_value' } })
        end
      end

      context 'when no asset data exists' do
        let(:mapped_assets_form_data) { { 123 => {} } }
        let(:asset_visible_data) { {} }
        let(:offboarding_request) { double('OffboardingRequest', asset_enabled?: false) }

        it 'should return empty array' do
          result = obj.get_asset_data(check_list_entry, ticket_group_id)
          expect(result).to eq([])
        end
      end

      context 'when asset_enabled and not asset_template' do
        let(:mapped_assets_form_data) { { 123 => { 'group_1' => { 'asset_field' => 'value' } } } }
        let(:asset_visible_data) { { 123 => { 'visible_field' => 'visible_value' } } }
        let(:offboarding_request) { double('OffboardingRequest', asset_enabled?: true) }

        before do
          allow(obj).to receive(:fetch_visible_data).with(check_list_entry, asset_visible_data, false).and_return({ 'visible_field' => 'visible_value' })
        end

        it 'should return visible data instead of mapped data' do
          result = obj.get_asset_data(check_list_entry, ticket_group_id)
          expect(result).to eq({ 'visible_field' => 'visible_value' })
        end
      end

      context 'when asset_template is true' do
        let(:asset_template_entry) { double('CheckListEntry', id: 123, asset_template?: true) }
        let(:mapped_assets_form_data) { { 123 => { 'group_1' => { 'asset_field' => 'value' } } } }
        let(:asset_visible_data) { {} }
        let(:offboarding_request) { double('OffboardingRequest', asset_enabled?: true) }

        it 'should return formatted asset data even when asset_enabled' do
          result = obj.get_asset_data(asset_template_entry, ticket_group_id)
          expect(result).to eq({ assets_form_data: { 'asset_field' => 'value' } })
        end
      end
    end

    it 'should create tickets with 2nd stakeholder fields' do
      user = @account.users.last
      create_v2_fields_and_actors_with_attachment
      [create_assets(user, @account.groups_from_cache.first.id), create_assets(user, @account.groups_from_cache.first.id), create_assets(user, @account.groups_from_cache.first.id)]
      asset_field_id1 = '1b2ef'
      asset_field_id2 = '7effd'
      asset_field_id3 = '8bcnt'
      asset_field_id4 = 'v567q'
      common_field_id = '1ef2a'
      hr_field1 = double('Field', id: '1bds2ef', name: 'cf_field2', field_class: 'actor_2', type: 1001, label: 'Field 2', editable: false, type: 'text', field_options: {'date_only' => true}, field_type: 'custom_text', data_source: 0, choices: [double('Choice', value: 'Choice 1', dependent_ids: [], sample: double('Value', value: 'Value1'))])
      asset_field_hash1 = { id: asset_field_id1, name: 'cf_select_action_that_needs_to_be_taken_for_this_asset', type: 1003, label: 'Select action that needs to be taken for this asset', value: 'Reclaim access', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [{ id: asset_field_id2, name: 'cf_asset_rec_1', type: 1003, label: 'Asset Rec 1', value: 'Rec 1', options: 'dependent', options_meta: [{id: '7effd', name: 'cf_sw_rec_1', type: 1003, label: 'Asset Rec 1', value: 'Rec 1', options: 'dependent'}]}, { id: asset_field_id3, name: 'cf_asset_rec_2', type: 1001, label: 'Asset Rec 2', value: 'Rec 2' }] }
      asset_field_hash2 = { id: asset_field_id4, name: 'cf_select_action_that_needs_to_be_taken_for_this_asset', type: 1003, label: 'Select action that needs to be taken for this asset', value: 'Transfer Ownership', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [{ id: asset_field_id2, name: 'cf_transfer_ownership_to', type: 1001, label: 'Transfer ownership to', value: 'Rec 1' }] }
      asset_field_hash3 = { id: asset_field_id3, name: 'cf_select_action_that_needs_to_be_taken_for_this_asset', type: 1003, label: 'Select action that needs to be taken for this asset', value: 'No Action', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [] }
      asset3 = @account.config_items.last
      asset2 = @account.config_items.find(asset3.id - 1)
      asset1 = @account.config_items.find(asset3.id - 2)
      actor_form = [hr_field1]
      asset_form_fields = {asset1.id => [asset_field_hash1], asset2.id => [asset_field_hash2], asset3.id => [asset_field_hash3], common_fields: [{ id: common_field_id, name: 'cf_test1', type: 1001, label: 'test1', value: '' }]}
      form_data = build_form_data(actor_form, asset_form_fields)
      form = @account.employee_offboarding_form
      form.form_data[:active_stakeholder_id] = @initiator_id
      form.form_data[:asset_ticket_creation] = true
      form.save!(validate: false)
      asset_form = @account.offboarding_asset_form
      asset_form.form_data[:active_stakeholder_id] = @initiator_id
      asset_form.active = true
      asset_form.save
      @account.offboarding_templates.delete_all
      actor_id = @initiator_id
      field_data = ["#{actor_id}.1bds2ef", "#{actor_id}.1bvssef", '2.1da2ef']
      asset_data = ["#{actor_id}.#{asset_field_id1}", "#{actor_id}.#{asset_field_id2}", "#{actor_id}.#{common_field_id}"]
      create_templates({field_data: field_data, asset_data: asset_data})
      asset_template = @account.offboarding_templates.select { |record| record.asset_template? }.first
      asset_template.template_data.dig(:custom_data)[:group_id] = @account.groups_from_cache.first.id
      asset_template.save
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(asset_data: nil)&.last&.requestable_id).should be true
      TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id).count.should eql(OffboardingHelper::DEFAULT_NESTED_LVL_TEMPLATES_COUNT)
      @account.tickets.find(@account.offboarding_requests.last.ticket_id).offboarding_data.asset_data({transform_entity_attachments: true})
      @account.tickets.find(@account.offboarding_requests.last.ticket_id).offboarding_data.software_data({transform_entity_attachments: true})
    ensure
    end

    it 'should create tickets without visible 2nd stakeholder fields' do
      create_workspace(primary: false)
      user = @account.users.last
      [create_assets(user), create_assets(user), create_assets(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      asset_field_id1 = '1b2ef'
      asset_field_id3 = '8bcnt'
      common_field_id = '1ef2a'
      asset_field_hash1 = { id: asset_field_id1, name: 'cf_select_action_that_needs_to_be_taken_for_this_asset', type: 1003, label: 'Select action that needs to be taken for this asset', value: 'Reclaim access', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [{ id: asset_field_id3, name: 'cf_asset_rec_2', type: 1001, label: 'Asset Rec 2', value: 'Rec 2' }] }
      asset_field_hash2 = { id: asset_field_id3, name: 'cf_select_action_that_needs_to_be_taken_for_this_asset', type: 1003, label: 'Select action that needs to be taken for this asset', value: 'No Action', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [] }
      asset3 = @account.config_items.last
      asset1 = @account.config_items.find(asset3.id - 2)
      asset_form_fields = {asset1.id => [asset_field_hash1], asset3.id => [asset_field_hash2], common_fields: [{id: common_field_id, name: 'cf_test1', type: 1001, label: 'test1', value: ''}]}
      form_data = build_form_data(actor_form.fields, asset_form_fields)
      form = @account.employee_offboarding_form
      form.form_data[:asset_ticket_creation] = true
      form.form_data[:active_stakeholder_id] = @initiator_id
      form.save!(validate: false)
      @account.offboarding_templates.delete_all
      asset_data = []
      create_templates({asset_data: asset_data})
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(asset_data: nil)&.last&.requestable_id).should be true
      TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id).count.should eql(OffboardingHelper::DEFAULT_NESTED_LVL_TEMPLATES_COUNT)
    ensure
    end

    it 'should handle when offboarding asset data is empty' do
      requests_count = @account.offboarding_requests.count
      user = @account.users.last
      [create_assets(user), create_assets(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      asset_form = @account.offboarding_asset_form
      asset_form.active = true
      asset_form.save
      form_data = construct_form_data(actor_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:asset_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'should create asset ticket based when asset form is active' do
      requests_count = @account.offboarding_requests.count
      user = @account.users.last
      [create_assets(user), create_assets(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      asset_form = @account.offboarding_asset_form.actor_form(@initiator_id)
      ast_form = @account.offboarding_asset_form
      ast_form.active = true
      ast_form.save
      form_data = construct_form_data(actor_form.fields, asset_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:asset_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'should create asset ticket when account is multi worksapce_mode' do
      begin
        requests_count = @account.offboarding_requests.count
        user = @account.users.last
        ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
        ws.save
        [create_assets(user), create_assets(user)]
        actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
        asset_form = @account.offboarding_asset_form.actor_form(@initiator_id)
        ast_form = @account.offboarding_asset_form
        ast_form.active = true
        ast_form.save
        form_data = construct_form_data(actor_form.fields, asset_form.fields)
        form = @account.employee_offboarding_form
        form.form_data[:asset_ticket_creation] = true
        form.save!(validate: false)
        offb_asset_template = @account.offboarding_templates.select { |record| record.asset_template? }.first
        offb_asset_template.template_data[:custom_data][:managed_by_groups] = false
        offb_asset_template.save
        post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
        asset_id = user.config_items.first.id.to_s
        asset_data = {asset_id => [{'id': asset_id}]}
        allow_any_instance_of(Offboarding::OffboardingData).to(receive(:asset_data).and_return(asset_data))
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        end
        @account.offboarding_requests.count.should eql(requests_count + 1)
      ensure
        @account.workspaces.find_by(state: Workspace::WORKSPACE_STATE[:draft]).destroy
      end
    end

    it 'should handle cases for no secondary stakeholder sw case 1' do
      offb_req = double('Offboarding Request', software_enabled?: false)
      sw_form = @account.offboarding_asset_form
      sw_form.form_data[:active_stakeholder_id] = @initiator_id
      sw_form.active = false
      sw_form.save
      ticket_worker = Offboarding::TicketWorker.new
      software1 = double('Software1', name: 'Software1', worksapce_id: 1)
      ticket_worker.instance_variable_set(:@software_form_data, nil)
      ticket_worker.instance_variable_set(:@offboarding_request, offb_req)
      ticket_worker.safe_send(:sw_hash_based_on_config, 1, software1, @account.offboarding_templates.first, [])
    end

    it 'should handle cases for no secondary stakeholder sw common' do
      offb_req = double('Offboarding Request', software_enabled?: false)
      sw_form = @account.offboarding_asset_form
      sw_form.form_data[:active_stakeholder_id] = @initiator_id
      sw_form.active = false
      sw_form.save
      ticket_worker = Offboarding::TicketWorker.new
      ticket_worker.instance_variable_set(:@software_form_data, nil)
      ticket_worker.instance_variable_set(:@offboarding_request, offb_req)
      ticket_worker.instance_variable_set(:@offboarding_form, @account.employee_offboarding_form)
      ticket_worker.safe_send(:update_sw_data, @account.offboarding_templates.first, [])
    end

    it 'should handle cases for no secondary stakeholder sw case 2' do
      sw1 = { filter_by_status_code: {
        1 => double('Software', name: 'Software A', workspace_id: 1),
        2 => double('Software', name: 'Software B', workspace_id: 2) } }
      sw_form = @account.offboarding_asset_form
      sw_form.form_data[:active_stakeholder_id] = @initiator_id
      sw_form.active = false
      sw_form.save
      ticket_worker = Offboarding::TicketWorker.new
      ticket_worker.instance_variable_set(:@software_form_data, {name: 'sw1'})
      ticket_worker.instance_variable_set(:@user_softwares, sw1)
      ticket_worker.instance_variable_set(:@user_softwares, sw1)
      ticket_worker.instance_variable_set(:@mapped_sw_form_data, {})
      ticket_worker.safe_send(:process_sw_disabled, @account.offboarding_templates.first)
    end

    it 'should create tickets when there is no assets or softwares' do
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      asset_form = @account.offboarding_asset_form
      asset_form.form_data[:active_stakeholder_id] = @initiator_id
      asset_form.active = true
      asset_form.save
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      user_id = @account.offboarding_requests.last.offboarding_user_id
      user = @account.all_users.find(user_id)
      user.config_items = []
      user.save
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end

    it 'should create software ticket based on the flag' do
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end

    it 'should handle when offboarding software_data is not present for a request' do
      requests_count = @account.offboarding_requests.count
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      offb_req = @account.offboarding_requests.last
      Offboarding::OffboardingData.find(offb_req.actor_data.where.not(software_data: [nil, {}]).last.id).destroy
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'should handle when software_statuses is nil for a request' do
      requests_count = @account.offboarding_requests.count
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      sof_form = @account.offboarding_software_form
      sof_form.form_data[:actors].find { |field| field[:id] == 1 }[:software_statuses] = nil
      sof_form.save
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'should validate user software data when the sw form is not active' do
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      sof_form = @account.offboarding_software_form
      sof_form.active = true
      sof_form.save
      form_data = construct_form_data(actor_form.fields, nil, nil)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
    end
    it 'should validate user software data when there is no software template' do
      @account.offboarding_templates.delete_all
      asset_field_id1 = 'abcd'
      actor_id = active_second_stakeholder_id(@account.offboarding_asset_form)
      asset_data = ["#{actor_id}.#{asset_field_id1}"]
      create_templates_without_spl_tkt_template({asset_data: asset_data})
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      sof_form = @account.offboarding_software_form
      sof_form.active = true
      sof_form.save
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
    end

    it 'should create managed software tickets' do
      requests_count = @account.offboarding_requests.count
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      sof_form = @account.offboarding_software_form
      sof_form.active = true
      sof_form.save
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = false
      form.save!(validate: false)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(nil)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      @account.offboarding_requests.count.should eql(requests_count + 1)
    ensure
    end

    it 'should create software ticket when software is selected' do
      requests_count = @account.offboarding_requests.count
      user = @account.users.last
      [create_softwares(user, :managed), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      sof_form = @account.offboarding_software_form
      sof_form.active = true
      sof_form.save
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      software_id = user.applications.first.id.to_s
      software_data = {software_id => [{'id': software_id, 'name': 'sw1', 'workspace_id': 1}]}
      allow_any_instance_of(Offboarding::OffboardingData).to(receive(:software_data).and_return(software_data))
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
      end
      @account.offboarding_requests.count.should eql(requests_count + 1)
    end

    it 'should check link validity for cancelled request' do
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      @offboarding_request = create_offboarding_request(form_data.to_json)
      @offboarding_request.status = Offboarding::Constants::STATUS[:cancelled]
      @offboarding_request.save
      ob_req = @offboarding_request
      params = {id: ob_req.display_id, actor: 2}
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'should construct software data and asset data using the form data filled' do
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      @offboarding_request = create_offboarding_request(form_data.to_json)
      @offboarding_request.request_data[:actors] = '{"1"=>{"value"=>2433, "internal"=>true}, "2"=>{"value"=>2433, "internal"=>true}}'
      @controller.instance_variable_set(:@actor_id, @initiator_id)
      @controller.instance_variable_set(:@offboarding_request, @offboarding_request)
      @controller.instance_variable_set(:@software_form_actor, @initiator_id)
      @controller.instance_variable_set(:@asset_form_actor, @initiator_id)
      @controller.instance_variable_set(:@request_data, @offboarding_request.request_data)
      @controller.send(:get_details)
      @controller.response.status.should eql(200)
    end

    it 'should check link validity when delegation flag is enabled' do
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      @offboarding_request = create_offboarding_request(form_data.to_json)
      @offboarding_request.status = Offboarding::Constants::STATUS[:in_progress]
      @offboarding_request.save
      ob_req = @offboarding_request
      params = {id: ob_req.display_id, actor: 2}
      get :get_details, params: params
      response.should render_template(partial: 'public/approvals/_token_expired')
    end

    it 'should check link validity when delegation flag is disabled' do
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      @offboarding_request = create_offboarding_request(form_data.to_json)
      @offboarding_request.status = Offboarding::Constants::STATUS[:in_progress]
      @offboarding_request.save
      ob_req = @offboarding_request
      params = {id: ob_req.display_id, actor: 2}
      get :get_details, params: params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should call redirect_for_inactive_actor on get details with inactive actor' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      create_offboarding_request(form_data.to_json)
      @offboarding_request = @account.offboarding_requests.last
      expect(controller).to receive(:redirect_for_inactive_actor).and_call_original
      expect(controller).to receive(:render_with).with('form_message').and_call_original
      params = {id: @offboarding_request.display_id, actor: @account.offboarding_asset_form.active_actor_ids.max + 1}
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'should call redirect_for_inactive_actor on get details with inactive actor and form filled' do
      allow(controller).to receive(:check_link_validity).and_return(true)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      create_offboarding_request(form_data.to_json)
      @offboarding_request = @account.offboarding_requests.last
      allow(controller).to receive(:redirect_for_inactive_actor).and_call_original
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:form_filled?).and_return(true)
      expect(controller).to receive(:render_with).with('form_message', 'success').and_call_original
      params = {id: @offboarding_request.display_id, actor: @account.offboarding_asset_form.active_actor_ids.max + 1}
      get :get_details, params: params
      response.should render_template 'public/employee_onboarding/_new_common_onboarding_form_message'
    end

    it 'access is denied on getting details when cmdb feature is removed for current account' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      ob_req = @account.offboarding_requests.last
      params = {id: ob_req.display_id, actor: 2}
      current_account.remove_feature(FeatureConstants::CMDB)
      current_account.clear_account_features_cache
      get :get_details, params: params
      expect(response).to have_http_status(302)
    end

    it 'validate offboarding request before getting details when current user is not offboarding user' do
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      ob_req = @account.offboarding_requests.last
      params = {id: ob_req.display_id, actor: 2}
      current_account.remove_feature(:offboarding)
      current_account.clear_account_features_cache
      # Same account_id can be multiple Account instances; User#offboarding_user? uses memoized feature_from_cache.
      @user.account&.reset_feature_from_cache_variable
      get :get_details, params: params
      expect(response).to have_http_status(302)
    end

    it 'access is denied on validating empty offboarding request' do
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      @controller.send(:valid_offboarding_requester?)
      expect(response).to have_http_status(302)
    end

    it 'should create software ticket without software form' do
      user = @account.users.last
      [create_softwares(user, :managed), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end

    it 'should create software ticket with software form' do
      user = @account.users.last
      [create_softwares(user, :managed), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form
      software_form.active = true
      software_form.save!(validate: false)
      sw_actor_form = software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, sw_actor_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end

    it 'should create software ticket with 2nd stakeholder fields' do
      field1 = double('Field', name: 'employee_name')
      field2 = double('Field', name: 'non_default_field')
      fields = [field2, field1]
      user = @account.users.last
      [create_softwares(user, :managed), create_softwares(user, :managed)]
      sw_field_id1 = '1b2ef'
      sw_field_id2 = '7effd'
      sw_field_id3 = '8bcnt'
      common_field_id = '1ef2a'
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      sw_field_hash1 = { id: sw_field_id1, name: 'cf_select_action_that_needs_to_be_taken_for_this_software', type: 1003, label: 'Select action that needs to be taken for this software', value: 'Reclaim access', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [{ id: sw_field_id2, name: 'cf_sw_rec_1', type: 1001, label: 'Asset Rec 1', value: 'Rec 1' }, { id: sw_field_id3, name: 'cf_sw_rec_2', type: 1001, label: 'Asset Rec 2', value: 'Rec 2' }] }
      sw_field_hash3 = { id: '7effd', name: 'cf_sw_rec_2', type: 1003, label: 'Asset Rec 3', value: 'Rec 3', options: 'dependent', options_meta: [{id: '7effd', name: 'cf_sw_rec_1', type: 1003, label: 'Asset Rec 1', value: 'Rec 1', options: 'dependent'}]}
      sw2 = @account.users.last.applications.last
      sw1 = @account.users.last.applications.find(sw2.id - 1)
      sw_form_fields = {sw1.id => [sw_field_hash1], sw2.id => [sw_field_hash3], common_fields: [{id: common_field_id, name: 'cf_test1', type: 1001, label: 'test1', value: ''}]}
      form_data = build_form_data(actor_form.fields, actor_form.fields, sw_form_fields)
      software_form = @account.offboarding_software_form
      software_form.active = true
      software_form.save!(validate: false)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      @account.offboarding_templates.delete_all
      actor_id = active_second_stakeholder_id(@account.offboarding_software_form)
      sw_data = ["#{actor_id}.#{sw_field_id1}", "#{actor_id}.#{sw_field_id2}", "#{actor_id}.#{common_field_id}"]
      create_templates({software_data: sw_data})
      user_softwares = {}
      user_softwares[:filter_by_status_code] = user.applications.where(status_id: Offboarding::Constants::DEFAULT_SOFTWARE_STATUS).index_by(&:id)
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      obj = TicketCreation.new
      obj.process_mapped_sw_data({(sw2.id + 1) => sw_form_fields[sw1.id]}, user_softwares&.dig(:filter_by_status_code), nil, nil, nil)
      obj.format_section_fields(sw_field_hash3, ['7effd'], [], false)
      obj.format_section_fields(sw_field_hash3, nil, [], false)
      obj.fetch_visible_data(nil, nil, true)
      obj.validate_checklist?(@account.offboarding_templates.first)
      obj.get_handled_data(nil, false, nil)
      obj.fetch_default_field(fields)
      obj.build_field_data_hash(@account.offboarding_templates.first, {})
      obj.fetch_visible_data(nil, nil, true)
    end

    it 'should create software ticket without visible 2nd stakeholder fields' do
      user = @account.users.last
      [create_softwares(user, :managed), create_softwares(user, :managed)]
      sw_field_id1 = '1b2ef'
      sw_field_id3 = '8bcnt'
      common_field_id = '1ef2a'
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      sw_field_hash1 = { id: sw_field_id1, name: 'cf_select_action_that_needs_to_be_taken_for_this_software', type: 1003, label: 'Select action that needs to be taken for this software', value: 'Reclaim access', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [{ id: sw_field_id3, name: 'cf_sw_rec_1', type: 1001, label: 'Asset Rec 1', value: 'Rec 1' }] }
      sw_field_hash2 = { id: sw_field_id3, name: 'cf_select_action_that_needs_to_be_taken_for_this_software', type: 1003, label: 'Select action that needs to be taken for this software', value: 'Transfer Ownership', options: 'dynamic', choiceId: '984bfb2e-4dc3-41bb-aa10-372218e5a5b4', options_meta: [] }
      sw2 = @account.users.last.applications.last
      sw1 = @account.users.last.applications.find(sw2.id - 1)
      sw_form_fields = {sw1.id => [sw_field_hash1], sw2.id => [sw_field_hash2], common_fields: [{id: common_field_id, name: 'cf_test1', type: 1001, label: 'test1', value: ''}]}
      form_data = build_form_data(actor_form.fields, actor_form.fields, sw_form_fields)
      software_form = @account.offboarding_software_form
      software_form.active = true
      software_form.save!(validate: false)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      @account.offboarding_templates.delete_all
      sw_data = []
      create_templates({software_data: sw_data})
      post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
    ensure
    end

    it 'should not throw error without software status' do
      user = @account.users.last
      [create_softwares(user, :restricted), create_softwares(user, :restricted)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end
  end

  context 'Approvals' do

    before_all do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @requester_group = add_requester_group(@account)
      @agent_group = create_group(@account, {name:  Faker::Name.name})
      @agent = get_admin
      @initiator_id = Offboarding::Constants::INITIATOR
      @initiator_form_name = "actor_#{@initiator_id}"
      build_form
      build_asset_form
      build_software_form
      create_templates if @account.offboarding_templates.blank?
      update_form_group(@account, [@agent_group.id], true)
      build_mail
      @account.employee_offboarding_form.clear_eof_groups
      @account.reload
      delete_all_actors_with_forms(@account.employee_offboarding_form)
      create_v2_fields_and_actors
      @account.employee_offboarding_form.update_active(true)
      @account.employee_offboarding_form.clear_eof_groups
      @account.reload
      create_approval_flow
    end

    before(:each) do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      @account.clear_offboarding_groups_from_cache
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      @account.employee_offboarding_form.update_active(true)
      allow(controller).to receive(:check_owner).and_return(true)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(@account.users.last.id)
    end

    it 'should create other software ticket based on the flag' do
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
      software_form = @account.offboarding_software_form.actor_form(@initiator_id)
      form_data = construct_form_data(actor_form.fields, nil, software_form.fields)
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      post :create , params: { 'actor' => @initiator_id , 'actor_data_attributes' => form_data.to_json }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      child_ticket_ids = Helpdesk::MajorMinorTicket.where(major_ticket_id: @account.offboarding_requests.last.ticket_id)&.map(&:minor_ticket_id)
      child_ticket_ids << TicketMappings.where(predecessor_ticket_id: child_ticket_ids)&.map(&:successor_ticket_id) if child_ticket_ids
      child_ticket_ids&.flatten&.uniq&.include?(Offboarding::OffboardingData.where.not(software_data: nil)&.last&.requestable_id).should be true
    end

    it 'send approval' do # mail to the department head and Reporting Manager if workflow is configured" do
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id}) }
      Sidekiq::Testing.inline! do
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      ticket.reload
      ticket.approvals.count.should_not be_nil
    end

    it 'should send approval mails to RM only if trigger option is selected' do
      create_approval_flow(['-3'])
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = { fields: { department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: true}}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      allow_any_instance_of(Itil::Department).to receive(:head).and_return(@account.users.last)
      stub_const('Va::Action::REPORTING_MANAGER', @account.users.last.id)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should not send approval mails to RM only if aut_approve option is selected for offboarding ticket' do
      create_approval_flow(['-3'])
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = { fields: { department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: false}}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      allow_any_instance_of(Itil::Department).to receive(:head).and_return(@account.users.last)
      stub_const('Va::Action::REPORTING_MANAGER', @account.users.last.id)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should send approval mails to Dept Head only if trigger option is selected' do
      create_approval_flow(['0'])
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = { fields: { department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: false}}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      allow_any_instance_of(Itil::Department).to receive(:head).and_return(@account.users.last)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should send approval mails both RM only and Dept Head if trigger option is selected' do
      create_approval_flow(['0', '-3'])
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = {fields: {department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: true}}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should auto approve requests when do not trigger option is selected for offboarding' do
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = {fields: {department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {} }
      form_data[:auto_approve] = {}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should not auto approve requests department id not selected for offboarding' do
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = {fields: {department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: false}}
      form_data[:auto_approve] = {}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      user = @account.users.last
      [create_softwares(user), create_softwares(user)]
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      allow_any_instance_of(Itil::Department).to receive(:head).and_return(@account.users.last)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:department_id).and_return(nil)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should_not be_nil
    end

    it 'should not auto approve requests ticket type is onboarding and not offboarding coverage' do
      form_data = @account.employee_offboarding_form.form_data
      form_data[:approvals] = {fields: {department: @approval_fields['department_name'], reporting_manager: @approval_fields['reporting_manager']}, auto_approve: {department: true, reporting_manager: false}}
      form_data[:auto_approve] = {}
      @account.employee_offboarding_form.form_data = form_data
      @account.employee_offboarding_form.save!(validate: false)
      form_data = construct_form_data(@initiator_form.fields)
      create_offboarding_request(form_data.to_json)
      ticket = create_ticket({status: 2})
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      user = @account.users.last
      form = @account.employee_offboarding_form
      form.form_data[:software_ticket_creation] = true
      form.save!(validate: false)
      allow_any_instance_of(Itil::Department).to receive(:head).and_return(user)
      stub_const('Va::Action::REPORTING_MANAGER', user.id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:offboarding?).and_return(false)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        # workflow should be triggered below
        ticket.priority = 3
        ticket.save!
      end
      expect(response).to be_successful
      ticket.approvals.count.should be_eql(0)
    end

  end

  def create_assets(user, group_id = nil)
    computer_type_id = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer] }).id
    cmdb_item = @account.config_items.create({ author_type: 'User', author_id: user.id, ci_type_id: computer_type_id, name: Faker::Lorem.characters(number: 30)})
    cmdb_item.group_id = group_id if group_id.present?
    cmdb_item.update(user_id: user.id)
  end

  def create_softwares(user, status = :ignored)
    sw = create_cmdb_application(name: Faker::Lorem.characters(number: 30), status: Cmdb::Application::STATUS_CODES.key(status), managed_by_id: user.id)
    user.applications << sw
    user.save!
  end

  def create_approval_flow(approval_value = ['0', '-3'])
    # Create approvals workflow
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40111 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 40111}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    create_node({label: 'send approval mail', wf_node: 40111, data: {'target' => 'ticket', 'actions' => [{name: 'send_approval_mail', value: approval_value, approval_type: '1'}]} }, event.id)
    workflow.update_dependencies
    update_workflow(workflow, {})
    @initiator_form = @account.employee_offboarding_form.actor_form
    @approval_fields = @initiator_form.fields.each_with_object({}) { |field, res| res[field.name] = field.id if %w[department_name reporting_manager].include?(field.name) }
  end

  describe '#load_user_requests' do

    before do
      create_offboarding_template({name: 'Parent Template'}, true)
      @user = create_dummy_customer
    end

    it 'loads closed offboarding requests' do
      @test_object = Object.new.extend(SupportOffboardingControllerMethods)
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:session).and_return(eof_created_by: nil)
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:params).and_return(eof_created_by: @account.users.last, category: 'closed')
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:set_cookie).and_return(:closed)
      @current_filter = :closed
      load_user_requests
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:params).and_return(eof_created_by: @account.users.last, category: 'dummy')
      @test_object.safe_send(:get_status)
    end
  end

  context 'handling offboarding request fail case' do
    it('throw exception while creating offboarding request') do
      @controller.instance_variable_set(:@offboarding_request, nil)
      @controller.send(:create)
    end

    it('throw exception while creating offboarding request') do
      @controller.instance_variable_set(:@offboarding_request, nil)
      @controller.send(:update)
    end
  end
end
