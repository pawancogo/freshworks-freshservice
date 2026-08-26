require 'spec_helper'

RSpec.describe Support::ApprovalsController do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ApprovalsMicroserviceHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @account.approvals.active_approvals.destroy_all
  end

  before(:each) do
    log_in(@user)
  end

  describe 'Pending Approvals' do

    before(:each) do
      @req = add_new_user(@account)
    end
    it 'should display no pending approvals' do
      log_in(@req)
      get :pending
      response.should render_template "support/approvals/_approval_list"
      response.body.should =~ /There are no pending approvals/
    end

    it 'should list pending service request approvals' do
      sr = create_ticket(:ticket_type => 'Service Request')
      log_in(@user)
      create_service_request_approval(approvable: sr, member_id: @req.id)
      log_in(@req)
      get :pending
      response.should render_template "support/approvals/_approval_list"
      response.body.should =~ /#{sr.subject}/
    end

    it 'should list pending changes approvals' do
      change = create_change({requester_id: @req.id})
      cab = create_itil_cab
      cab.populate_agents(:agent_list => @req.id)
      create_approval(approvable: change, member_id: @req.id, delegatee_id: @agent.id)
      log_in(@req)
      get :pending
      response.should render_template "support/approvals/_approval_list"
      response.body.should =~ /#{change.subject}/
    ensure
      change&.destroy
    end
  end

  describe 'Historic Approvals' do

    it 'should display no historic approvals' do
      requester = add_new_user(@account)
      log_in(requester)
      get :pending, params: { approval_filter: 'historic' }, format: 'js'
      response.should render_template 'support/approvals/_approval_list'
      response.body.should =~ /There are no historic approvals/
    end

    it 'should list historic approvals' do
      requester = add_new_user(@account)
      change = create_change({ requester_id: requester.id })
      create_approval(approvable: change, member_id: requester.id, status: 1)
      log_in(requester)
      get :pending, params: { approval_filter: 'historic' }, format: 'js'
      response.should render_template 'support/approvals/_approval_list'
      response.body.should =~ /#{change.subject}/
    end
  end

  describe '#service_params workspace_ids filtering' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      @user = add_test_agent
      @req = add_new_user(@account)
      @ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
    end

    context 'when multiple_portals_itsm is not enabled' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      end

      it 'does not include workspace_ids in payload' do
        log_in(@req)
        controller_instance = controller
        payload = controller_instance.send(:service_params)
        expect(payload).not_to have_key(:workspace_ids)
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
        log_in(@req)
        payload = controller.send(:service_params)
        expect(payload).not_to have_key(:workspace_ids)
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
        log_in(@req)
        payload = controller.send(:service_params)
        expect(payload[:workspace_ids]).to eq(mapped_ids)
      end
    end
  end

  describe 'Approvals microservice cases' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      @user = add_test_agent
      @req = add_new_user(@account)
      @ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
    end

    context 'Pending approvals cases' do
      def rpc_name
        :SupportApprovalsList
      end

      it 'should list pending service request approvals' do
        log_in(@req)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending
        response.should render_template 'support/approvals/_approval_list'
        response.body.should =~ /#{@ticket.subject}/
      end

      it 'should display no pending approvals' do
        log_in(@req)
        mocked_response_hash = scoped_approvals_microservice_list_response
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending
        response.should render_template 'support/approvals/_approval_list'
        response.body.should =~ /There are no pending approvals/
      end
    end

    context 'Pending approvals cases' do
      def rpc_name
        :SupportApprovalsList
      end

      it 'should list historic service request approvals' do
        log_in(@req)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, params: { approval_filter: 'historic' }, format: 'js'
        response.should render_template 'support/approvals/_approval_list'
        response.body.should =~ /#{@ticket.subject}/
      end

      it 'should display no historic approvals' do
        log_in(@req)
        mocked_response_hash = scoped_approvals_microservice_list_response
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :pending, params: { approval_filter: 'historic' }, format: 'js'
        response.should render_template 'support/approvals/_approval_list'
        response.body.should =~ /There are no historic approvals/
      end
    end

    context 'when approval filter is set as pending' do
      it 'displays the pending approval list' do
        log_in(@req)
        cookies[:approval_filter] = Itil::Approval::DEFAULT_APPROVAL_VIEW
        get :pending, format: 'js'
        expect(response).to render_template('support/approvals/_approval_list')
      end
    end

    context 'when approvals response from microservice succeeds' do
      it 'renders approval list' do
        log_in(@req)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
        .and_return(instance_double('Approvals::V1::ResponseHandler', success?: true, response: { approvals: approvals_list, meta:{
          'current_page': 1,
          'per_page': 10,
          'total_pages':  1,
          'total_entries': approvals_list.size,
          'from':  1,
          'to': approvals_list.size
        }}))
        get :pending, format: 'js'
        expect(response).to render_template('support/approvals/_approval_list')
        expect(response.body).to match(/#{@ticket.subject}/)
      end
    end

    context 'when approvals response from microservice fails' do
      it 'renders empty list' do
        log_in(@req)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        approvals_list << scoped_approvals_microservice_base_response(options: {approvable_id: @ticket.id, approvable_type: @ticket.class.name})
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
        .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: { approvals: approvals_list, meta:{
          'current_page': 1,
          'per_page': 10,
          'total_pages':  1,
          'total_entries': approvals_list.size,
          'from':  1,
          'to': approvals_list.size
        }}))
        get :pending, format: 'js'
        expect(response).to render_template('support/approvals/_approval_list')
        expect(response.body).to match(/There are no pending approvals/)
      end
    end
  end
end
