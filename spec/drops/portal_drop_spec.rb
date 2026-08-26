# frozen_string_literal: true
require_relative '../spec_helper'

describe PortalDrop do
  include GroupHelper
  include TicketHelper
  include UsersHelper
  include Itil::ApprovalsMicroserviceHelper
  setup :activate_authlogic
  before_all do
    @account.make_current
  end
  let(:test_ticket) { create_ticket({status: 2}, create_group(@account, {name: 'Note drop'})) }

  let(:test_portal) do
    portal_attrs = { name: Faker::Lorem.words(number: 1).join, account_id: @account.id, shared_secret: 'dummy' }
    Portal.upsert(portal_attrs)
    Portal.find_by(portal_attrs)
  end

  let(:user) { add_new_user(@account) }

  before { allow(Account).to receive(:current).and_return(@account) }

  def stub_multiple_portals_flag(is_enabled = true)
    allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(is_enabled)
  end

  describe 'Portal pending approvals count' do
    context 'Flag disabled' do
      it 'should return the portal pending approvals count' do
        portal_drop = described_class.new(test_portal)
        user.make_current
        expect(portal_drop.pending_approvals_count).to eq(0)
      end
    end

    context 'Flag enabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        Thread.current[:http_user_agent] = 'test user agent'
        user.make_current
      end

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :ApprovalsCountByScope
      end

      it 'should return the portal pending approvals count' do
        portal_drop = described_class.new(test_portal)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        expect(portal_drop.pending_approvals_count).to eq(1)
      end

      it 'should return count as zero when there is any error in microservice' do
        portal_drop = described_class.new(test_portal)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        expect(portal_drop.pending_approvals_count).to eq(0)
      end
    end
  end

  describe 'Portal recent pending approvals' do
    context 'Flag disabled' do
      it 'should return the recent portal pending approvals' do
        portal_drop = described_class.new(test_portal)
        user.make_current
        expect(portal_drop.portal_user_recent_approvals).to be_blank
      end
    end

    context 'Flag enabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        Thread.current[:http_user_agent] = 'test user agent'
        user.make_current
      end

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :FilterMultipleApproval
      end

      it 'should return the portal pending approvals count' do
        portal_drop = described_class.new(test_portal)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
        mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        recent_approvals = portal_drop.portal_user_recent_approvals
        expect(recent_approvals).to be_present
        approval_drop = recent_approvals.first.to_liquid
        expect(approval_drop.delegatee_url).to be_present
        expect(approval_drop.approvable).to eq(test_ticket)
        expect(approval_drop.portal_url).to be_present
        expect(approval_drop.auth_url).to be_present
        expect(approval_drop.created_on).to be_present
      end

      it 'should return empty response when there is any error in microservice' do
        portal_drop = described_class.new(test_portal)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        expect(portal_drop.portal_user_recent_approvals).to be_blank
      end
    end
  end

  describe '#popular_services' do
    it 'popular items from cache or db ' do
      popular_items_key = Redis::RedisKeys::POPULAR_ITEMS % { account_id: @account.id }
      user.make_current
      BaseRedis.remove_key(popular_items_key)
      portal = described_class.new(test_portal)
      portal.popular_services
      expect(BaseRedis.get_key(popular_items_key)).to be_present
    end
  end

  describe '#portal_for_folder_visibility' do
    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'returns the portal source' do
        drop = described_class.new(test_portal)
        expect(drop.send(:portal_for_folder_visibility)).to eq(test_portal)
      end

      it 'memoizes the result on repeated calls' do
        drop = described_class.new(test_portal)
        drop.send(:portal_for_folder_visibility)
        drop.send(:portal_for_folder_visibility)
        expect(@account).to have_received(:multiple_portals_itsm_enabled?).once
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'returns nil' do
        drop = described_class.new(test_portal)
        expect(drop.send(:portal_for_folder_visibility)).to be_nil
      end
    end
  end

  describe '#SOLUTION_CATEGORIES_PATH' do
    context 'when multiple_portals_itsm_enabled? is true' do
      before { stub_multiple_portals_flag }

      it 'uses accessible_solution_categories as the scoper' do
        drop = described_class.new(test_portal)
        expect(test_portal).to receive(:accessible_solution_categories).and_call_original
        drop.solution_categories
      end

      it 'does not call solution_categories directly' do
        allow(test_portal).to receive(:accessible_solution_categories).and_call_original
        drop = described_class.new(test_portal)
        expect(test_portal).not_to receive(:solution_categories)
        drop.solution_categories
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { stub_multiple_portals_flag(false) }

      it 'uses solution_categories as the scoper' do
        drop = described_class.new(test_portal)
        expect(test_portal).to receive(:solution_categories).and_call_original
        drop.solution_categories
      end
    end
  end

  describe '#folders' do
    context 'when multiple_portals_itsm_enabled? is true' do
      before { stub_multiple_portals_flag }

      it 'passes the portal as the portal: keyword arg to visible()' do
        drop = described_class.new(test_portal)
        user.make_current

        folder_scope = double('FolderScope')
        category = double('Category', folders: folder_scope)
        allow(drop).to receive(:solution_categories).and_return([category])
        expect(folder_scope).to receive(:visible).with(user, portal: test_portal).and_return([])

        drop.folders
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { stub_multiple_portals_flag(false) }

      it 'passes nil as the portal: keyword arg to visible()' do
        drop = described_class.new(test_portal)
        user.make_current

        folder_scope = double('FolderScope')
        category = double('Category', folders: folder_scope)
        allow(drop).to receive(:solution_categories).and_return([category])
        expect(folder_scope).to receive(:visible).with(user, portal: nil).and_return([])

        drop.folders
      end
    end
  end
end
