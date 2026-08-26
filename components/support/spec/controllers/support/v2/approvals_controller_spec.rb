# frozen_string_literal: true
require 'spec_helper'
describe Support::V2::ApprovalsController do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include Itil::ApprovalsMicroserviceHelper
  include GroupHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @sr = create_ticket(ticket_type: 'Service Request')
    @account.approvals.active_approvals.destroy_all
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe 'Get Pending Approvals' do
    context 'for valid logged in user' do
      
      it 'fetched approvals should be blank when no approvals exist' do
        log_in(@user)
        get :pending, format: :json
        expect(JSON.parse(response.body)['approvals']).to be_blank
        expect(response).to have_http_status(:ok)
      end
      
      it 'should fetch requested_approvals' do
        log_in(@user)
        create_service_request_approval(approvable: @sr, member_id: @user.id)
        get :pending, format: :json, params: { per_page: 1 }
        approvals_resp = JSON.parse(response.body)['approvals']
        expect(approvals_resp).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        approvals_resp.size.should be_eql(1)
        approvals_resp = approvals_resp.first
        expect(approvals_resp['approvable']).not_to have_key('status')
        expect(approvals_resp['approvable']).not_to have_key('priority')
        expect(approvals_resp['approvable']).not_to have_key('requester')
      end

      it 'should fetch requested_approvals for mobile request' do
        log_in(@user)
        create_service_request_approval(approvable: @sr, member_id: @user.id)
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        get :pending, format: :json, params: { per_page: 1 }
        approvals_resp = JSON.parse(response.body)['approvals']
        expect(approvals_resp).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        approvals_resp.size.should be_eql(1)
        approvals_resp = approvals_resp.first
        expect(approvals_resp['approvable']).to have_key('status')
        expect(approvals_resp['approvable']).to have_key('priority')
        expect(approvals_resp['approvable']).to have_key('requester')
      end
    end

    context 'for non logged in user' do
      it 'should render unauthorized status' do
        get :pending, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'Get Historic Approvals' do
      it 'Historic approvals should be blank when no responded approvals present' do
        log_in(@user)
        get :pending, format: :json, params: { approval_filter: 'historic' }
        expect(JSON.parse(response.body)['approvals']).to be_blank
      end

      it 'Historic approvals should be displayed' do
        log_in(@user)
        create_approval(member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        create_service_request_approval(approvable: @sr, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        get :pending, format: :json, params: { approval_filter: 'historic' }
        res = JSON.parse(response.body)
        res['approvals'].size.should be_eql(2)
        sorted_approvals = res['approvals'].sort_by { |a| a['approval_status'] }
        assert_equal(sorted_approvals.first['approval_status'], Itil::Approval::APPROVAL_NAMES_BY_KEY[1].to_s)
        assert_equal(sorted_approvals.last['approval_status'], Itil::Approval::APPROVAL_NAMES_BY_KEY[2].to_s)
        assert_equal(sorted_approvals.last['approvable']['subject'], @sr.subject)
      end
    end

    context 'When cname is added for an account' do
      it 'should return approval urls in main portal domain if user access from main portal for assumed user' do
        allow_any_instance_of(Account).to receive(:host).and_return(Faker::Internet.domain_name)
        change = create_change({requester_id: @user.id})
        log_in(@user)
        create_approval(approvable: change, member_id: @user.id)
        session[:original_user] = @agent.id
        session[:assumed_user] = @user.id
        get :pending, format: :json
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body).with_indifferent_access
        response_body.dig(:approvals).first.dig(:approval_url).should include("#{request.host}")
      end

      it 'should return approval urls in cname portal domain if user access from cname portal for assumed user' do
        cname_domain = Faker::Internet.domain_name
        allow_any_instance_of(ActionController::TestRequest).to receive(:host).and_return(cname_domain)
        allow(ShardMapping).to receive(:lookup_with_domain).and_return(DomainMapping.find_by(account_id: @account.id).shard)
        allow(Portal).to receive(:fetch_by_url).and_return(@account.portals.first)
        change = create_change({requester_id: @user.id})
        log_in(@user)
        create_approval(approvable: change, member_id: @user.id)
        session[:original_user] = @agent.id
        session[:assumed_user] = @user.id
        get :pending, format: :json
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body).with_indifferent_access
        response_body.dig(:approvals).first.dig(:approval_url).should include(cname_domain)
      end
    end
  end

  describe 'Get Approvals from Approvals Service' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :SupportApprovalsList
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    context 'for valid logged in user' do
      it 'should fetch requested_approvals' do
        log_in(@user)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, format: :json, params: { per_page: 1 }
        expect(JSON.parse(response.body)['approvals']).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        JSON.parse(response.body)['approvals'].size.should be_eql(approvals_list.size)
        validate_json_schema(:private_support_v2_ticket_approvals, JSON.parse(response.body))
      end

      it 'should fetch requested_approvals when parallel approvals enabled' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        log_in(@user)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, format: :json, params: { per_page: 1 }
        expect(JSON.parse(response.body)['approvals']).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        JSON.parse(response.body)['approvals'].size.should be_eql(approvals_list.size)
      end

      it 'should fetch requested_approvals for ApprovalModuleMapping' do
        log_in(@user)
        member_agent = add_test_agent(@account)
        restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
        rest_group_approval_mapping = FactoryBot.create(:approval_module_mapping, actionable_id: restricted_group.id, actionable_type: 'Group', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: member_agent.id, actionable_method: 0)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: rest_group_approval_mapping.id, approvable_type: rest_group_approval_mapping.class.name })
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, format: :json, params: { per_page: 1 }
        expect(JSON.parse(response.body)['approvals']).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        JSON.parse(response.body)['approvals'].size.should be_eql(approvals_list.size)
        validate_json_schema(:private_support_v2_approval_module_mapping_approvals, JSON.parse(response.body))
      end

      it 'renders multiple JourneyRequestActivity approvables using JourneyRequestBlueprint :support_approvals' do
        log_in(@user)
        jra_id_a = 55_001
        jra_id_b = 55_002
        activity_a = JourneyRequestActivity.new(
          id: jra_id_a,
          account_id: @account.id,
          title: 'Background check',
          display_id: 42,
          journey_request_id: 100
        )
        activity_b = JourneyRequestActivity.new(
          id: jra_id_b,
          account_id: @account.id,
          title: 'Document review',
          display_id: 43,
          journey_request_id: 101
        )
        # JourneyRequestActivity.build -> JourneyService -> ApiHelper.fetch_journey_request_activities(ids.join(','), latest: ...)
        allow(Journeys::ApiHelper).to receive(:fetch_journey_request_activities) do |ids, latest: true|
          expect(latest).to eq(false)
          expect(ids.split(',').map(&:to_i)).to contain_exactly(jra_id_a, jra_id_b)
          [activity_a, activity_b]
        end

        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(
          options: {
            approvable_id: jra_id_a,
            approvable_type: 'JourneyRequestActivity',
            member_id: @user.id
          }
        )
        approvals_list << scoped_approvals_microservice_base_response(
          options: {
            approvable_id: jra_id_b,
            approvable_type: 'JourneyRequestActivity',
            member_id: @user.id
          }
        )
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, format: :json, params: { page: 1, per_page: 10, approval_filter: 'pending' }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['approvals'].size).to eq(2)
        by_title = body['approvals'].each_with_object({}) do |row, h|
          h[row.dig('approvable', 'title')] = row['approvable']
        end
        expect(by_title['Background check']).to include(
          'human_display_id' => 'JNY-100',
          'subject' => 'Background check',
          'type' => 'journey_request_activity',
          'source_name' => activity_a.source_name
        )
        expect(by_title['Document review']).to include(
          'human_display_id' => 'JNY-101',
          'subject' => 'Document review',
          'type' => 'journey_request_activity',
          'source_name' => activity_b.source_name
        )
      end

      it 'should return empty response when service response is not successful' do
        log_in(@user)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::FAILED_PRECONDITION, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        get :pending, format: :json, params: { per_page: 1 }
        expect(JSON.parse(response.body)).to be_empty
      end
    end

    context 'for non logged in user' do
      it 'should render unauthorized status' do
        get :pending, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'Get Historic Approvals' do
      it 'Historic approvals should be displayed' do
        log_in(@user)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @sr.id, approvable_type: @sr.class.name })
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, format: :json, params: { approval_filter: 'historic' }
        res = JSON.parse(response.body)
        expect(res['approvals']).to be_an_instance_of(Array)
        expect(response).to have_http_status(:ok)
        res['approvals'].size.should be_eql(approvals_list.size)
        validate_json_schema(:private_support_v2_ticket_approvals, res)
      end
    end
  end

  describe '#service_params workspace_ids filtering' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    context 'when multiple_portals_itsm is not enabled' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      end

      it 'does not include workspace_ids in payload' do
        log_in(@user)
        expect(controller.send(:service_params)).not_to have_key(:workspace_ids)
      end
    end

    context 'when multiple_portals_itsm is enabled and all workspaces mapped' do
      let(:portal) { Account.current.main_portal }

      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Portal).to receive(:current_or_main).and_return(portal)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(true)
      end

      it 'does not include workspace_ids in payload' do
        log_in(@user)
        expect(controller.send(:service_params)).not_to have_key(:workspace_ids)
      end
    end

    context 'when multiple_portals_itsm is enabled and specific workspaces mapped' do
      let(:portal) { Account.current.main_portal }
      let(:mapped_ids) { [1, 2] }

      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Portal).to receive(:current_or_main).and_return(portal)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
        allow(portal).to receive(:workspace_display_ids).and_return(mapped_ids)
      end

      it 'includes workspace_ids in payload' do
        log_in(@user)
        expect(controller.send(:service_params)[:workspace_ids]).to eq(mapped_ids)
      end
    end

    context 'when multiple_portals_itsm is enabled and no workspaces mapped' do
      let(:portal) { Account.current.main_portal }

      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Portal).to receive(:current_or_main).and_return(portal)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
        allow(portal).to receive(:workspace_display_ids).and_return([])
      end

      it 'defaults workspace_ids to [-1] in payload' do
        log_in(@user)
        expect(controller.send(:service_params)[:workspace_ids]).to eq([-1])
      end
    end
  end
end
