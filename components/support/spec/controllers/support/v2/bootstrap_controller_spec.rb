# frozen_string_literal: true
require 'spec_helper'
describe Support::V2::BootstrapController do
  include MobileHelper
  include ClientHelper
  include FactoryBot::Syntax::Methods

  setup :activate_authlogic

  describe '#workspaces_for_support_bootstrap_account' do
    it 'returns workspaces_from_cache unchanged when multiple_portals_itsm is disabled' do
      allow(controller).to receive(:current_account).and_return(@account)
      cached = @account.workspaces_from_cache
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(controller.send(:workspaces_for_support_bootstrap_account)).to eq(cached)
    end

    it 'filters to workspaces whose display_id is in restrict_workspace_ids_to_portal when multiple_portals_itsm is enabled' do
      allow(controller).to receive(:current_account).and_return(@account)
      ws_a = instance_double(Workspace, display_id: 1)
      ws_b = instance_double(Workspace, display_id: 2)
      allow(@account).to receive(:workspaces_from_cache).and_return([ws_a, ws_b])
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch)
        .with('restrict_workspace_ids_to_portal', [1, 2])
        .and_return([2])

      result = controller.send(:workspaces_for_support_bootstrap_account)

      expect(result).to eq([ws_b])
    end

    it 'returns no workspaces when portal strategy returns no allowed display ids' do
      allow(controller).to receive(:current_account).and_return(@account)
      ws = instance_double(Workspace, display_id: 99)
      allow(@account).to receive(:workspaces_from_cache).and_return([ws])
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch)
        .with('restrict_workspace_ids_to_portal', [99])
        .and_return([])

      expect(controller.send(:workspaces_for_support_bootstrap_account)).to eq([])
    end
  end

  describe '#filter_account_portals_for_current_user!' do
    let(:portal_json_options) { described_class::BOOTSTRAP_PORTAL_JSON_OPTIONS }

    it 'returns without changing payload when account payload is missing' do
      allow(controller).to receive(:current_user).and_return(@agent)
      account_information = { 'id' => 1, 'portals' => [{ 'id' => 999 }] }

      controller.send(:filter_account_portals_for_current_user!, account_information)

      expect(account_information['portals']).to eq([{ 'id' => 999 }])
    end

    it 'returns without changing payload when nested account is blank' do
      allow(controller).to receive(:current_user).and_return(@agent)
      account_information = { 'account' => {} }

      controller.send(:filter_account_portals_for_current_user!, account_information)

      expect(account_information['account']).to eq({})
    end

    it 'returns without changing payload when current_user is blank' do
      allow(controller).to receive(:current_user).and_return(nil)
      account_information = { 'account' => { 'id' => 1 } }

      controller.send(:filter_account_portals_for_current_user!, account_information)

      expect(account_information['account'].key?('portals')).to be(false)
    end

    it 'replaces account.portals with current_user portals serialised when account key is a string' do
      portal = instance_double(Portal)
      allow(portal).to receive(:serializable_hash).with(portal_json_options).and_return({ 'id' => 10, 'name' => 'P1' })
      relation = instance_double('ActiveRecord::Relation')
      allow(relation).to receive(:order).with(:id).and_return(relation)
      allow(relation).to receive(:to_a).and_return([portal])
      user = instance_double(User, portals: relation)
      allow(controller).to receive(:current_user).and_return(user)

      account_information = { 'account' => { 'id' => 1, 'portals' => [{ 'id' => 99 }] } }
      controller.send(:filter_account_portals_for_current_user!, account_information)

      expect(account_information['account']['portals']).to eq([{ 'id' => 10, 'name' => 'P1' }])
    end

    it 'replaces account.portals when account key is a symbol' do
      portal = instance_double(Portal)
      allow(portal).to receive(:serializable_hash).with(portal_json_options).and_return({ 'id' => 20 })
      relation = instance_double('ActiveRecord::Relation')
      allow(relation).to receive(:order).with(:id).and_return(relation)
      allow(relation).to receive(:to_a).and_return([portal])
      user = instance_double(User, portals: relation)
      allow(controller).to receive(:current_user).and_return(user)

      account_information = { account: { id: 1 } }
      controller.send(:filter_account_portals_for_current_user!, account_information)

      expect(account_information[:account]['portals']).to eq([{ 'id' => 20 }])
    end
  end

  describe '#account' do
    it 'calls filter_account_portals_for_current_user! when multiple_portals_itsm is enabled' do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      expect(controller).to receive(:filter_account_portals_for_current_user!).and_call_original
      get :account, format: :json
    end

    it 'does not call filter_account_portals_for_current_user! when multiple_portals_itsm is disabled' do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      expect(controller).not_to receive(:filter_account_portals_for_current_user!)
      get :account, format: :json
    end
  end

  context 'for user information' do

    it 'should list agent info successfully' do
      # mobile team want the endpoint only for requesters, just for in-case it can be use for agents too.
      log_in(@agent)
      get :me, format: :json
      expect(JSON.parse(response.body)['user']).to be_present
    end

    it 'should list requester info successfully' do
      user = create_dummy_customer
      log_in(user)
      get :me, format: :json
      expect(JSON.parse(response.body)['user']).to be_present
    end

    it 'should list requester info successfully' do
      user = create_dummy_customer
      log_in(user)
      domain = @account.full_domain
      @request.headers['jws-token'] = token_generator domain
      get :me, format: :json
      expect(JSON.parse(response.body)['user']).to be_present
    end

    context 'should return can_see_all_tickets_from_associated_workspaces', account_mode: :msp do

      let(:client) { create_client(primary: false) }
      let(:user1) { add_new_user( @account, { workspace_id: client.display_id} ) }
      let(:user2) { add_new_user( @account, { workspace_id: client.display_id, ticket_workspace_head: true } ) }

      before do
        client.make_current
      end

      it 'should return false when can_see_all_tickets_from_associated_workspaces is not present' do
        log_in(user1)
        get :me, format: :json
        assert_response(200)
        expect(JSON.parse(response.body)['user']['can_see_all_tickets_from_associated_workspaces']).to be_falsey
      end

      it 'should return true when can_see_all_tickets_from_associated_workspaces is checked' do
        log_in(user2)
        get :me, format: :json
        assert_response(200)
        expect(JSON.parse(response.body)['user']['can_see_all_tickets_from_associated_workspaces']).to be_truthy
      end
    end
  end

  context 'for account information' do

    it 'should list account info successfully' do
      log_in(@agent)
      get :account, format: :json
      expect(JSON.parse(response.body)['account']).to be_present
      expect(JSON.parse(response.body)['account'].key?('temp_features')).to be(true)
      expect(JSON.parse(response.body)['custom_translations']).to be_present
    end

    it 'should list account info successfully for requester' do
      user = create_dummy_customer
      log_in(user)
      get :account, format: :json
      expect(JSON.parse(response.body)['account']).to be_present
      expect(JSON.parse(response.body)['custom_translations']).to be_present
    end

    it 'should list account info successfully on allow_empty_extension? enabled' do
      allow_any_instance_of(Account).to receive(:allow_empty_extension?).and_return(true)
      user = create_dummy_customer
      log_in(user)
      get :account, format: :json
      expect(JSON.parse(response.body)['attachment_extension_config']).to be_present
    end

    it 'lists portals the current user can access in account.portals' do
      # Avoid UserSession.create! here: after Redis.current.flushdb (spec_helper), Authlogic can
      # reject the session with "Activate & Log in" when this example runs alone.
      allow(controller).to receive(:select_shard).and_yield
      allow(Sharding).to receive(:select_latest_shard).and_yield
      allow(controller).to receive(:current_account).and_return(@account)
      # Stubbing current_account skips retrieve_current_account, so @current_portal is never set and
      # set_portal would call nil.make_current → 500.
      main_portal = @account.portals.find_by(main_portal: true) || @account.portals.order(:id).first
      allow(controller).to receive(:current_portal).and_return(main_portal)
      allow(controller).to receive(:current_user).and_return(@agent)
      @account.make_current
      @agent.make_current
      FactoryBot.create(:portal, account: @account, main_portal: false)
      expect(@account.reload.portals.size).to be >= 2

      get :account, format: :json
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body)
      portals_json = body.dig('account', 'portals') || body['portals']
      expect(portals_json).to be_a(Array), -> { "expected portals array, keys=#{body.keys.inspect} body=#{response.body}" }
      portal_ids = portals_json.map { |p| p['id'] || p[:id] }
      expect(portal_ids).to eq(@agent.reload.portals.order(:id).ids)
    end

    context 'when ITSM multi-portal restricts workspaces to the current portal', account_mode: :itsm do
      before do
        allow(controller).to receive(:select_shard).and_yield
        allow(Sharding).to receive(:select_latest_shard).and_yield
      end

      it 'filters bootstrap workspaces using restrict_workspace_ids_to_portal' do
        # Same as portals example: avoid UserSession.create! when Authlogic rejects the session
        # (e.g. after Redis.current.flushdb in spec_helper) when this example runs alone.
        allow(controller).to receive(:current_account).and_return(@account)
        main_portal = @account.portals.find_by(main_portal: true) || @account.portals.order(:id).first
        allow(controller).to receive(:current_portal).and_return(main_portal)
        allow(controller).to receive(:current_user).and_return(@agent)
        @account.make_current
        @agent.make_current
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

        workspaces = @account.workspaces_from_cache
        first_id = workspaces.map(&:display_id).first
        skip 'no workspaces in test account' if first_id.blank?

        allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).and_wrap_original do |original, *args, **kwargs|
          if args.first == 'restrict_workspace_ids_to_portal'
            [first_id]
          else
            original.call(*args, **kwargs)
          end
        end

        get :account, format: :json
        assert_response(200)
        body = JSON.parse(response.body)
        account_payload = body['account'] || body
        ws_payload = account_payload['workspaces'] || body['workspaces']
        expect(ws_payload).to be_present
        expect(ws_payload.length).to eq(1)
        expect(ws_payload.first['id']).to eq(first_id)
      end
    end

    describe 'MSP mode', account_mode: :msp do
      before do
        log_in(@agent)
      end

      it 'returns all account portals without user-portal filtering' do
        FactoryBot.create(:portal, account: @account, main_portal: false)
        expect(@account.reload.portals.size).to be >= 2

        get :account, format: :json
        portal_ids = JSON.parse(response.body).dig('account', 'portals').map { |p| p['id'] }
        expect(portal_ids).to eq(@account.portals.order(:id).ids)
      end

      context 'when portal_requester_search config is disabled' do
        before do
          allow_any_instance_of(Portal).to receive(:config_enabled?).with(:portal_requester_search).and_return(false)
        end

        it 'should include portal_requester_search as false in portals array' do
          get :account, format: :json
          portals = JSON.parse(response.body).dig('account', 'portals')
          expect(portals).to be_present
          expect(portals.first['portal_requester_search']).to be(false)
        end
      end

      context 'when portal_requester_search config is enabled' do
        before do
          allow_any_instance_of(Portal).to receive(:config_enabled?).with(:portal_requester_search).and_return(true)
        end

        it 'should include portal_requester_search as true in portals array' do
          get :account, format: :json
          portals = JSON.parse(response.body).dig('account', 'portals')
          expect(portals).to be_present
          expect(portals.first['portal_requester_search']).to be(true)
        end
      end
    end
  end

  context 'for requester fields information' do

    it 'should list requester info successfully' do
      allow_any_instance_of(Mobile::MobileHelperMethods).to receive(:is_native_mobile?).and_return(true)
      user = create_dummy_customer
      log_in(user)
      get :requester_fields, format: :json
      expect(JSON.parse(response.body)['requester_fields']).to be_present
    end

    it 'should through access denied without native_mobile' do
      allow_any_instance_of(Mobile::MobileHelperMethods).to receive(:is_native_mobile?).and_return(false)
      user = create_dummy_customer
      log_in(user)
      get :requester_fields, format: :json
      expect(JSON.parse(response.body)['access_denied']).to be_eql(true)
    end
  end
end
