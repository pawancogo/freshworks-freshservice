# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal, type: :model do

  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  describe 'portal default mapped workspace resolution (draft fallback for agents)' do
    include WorkspaceTestHelper
    include UsersHelper

    let(:account) { @account }
    let(:agent) { account.users.technicians.first || account.users.detect(&:agent?) || account.users.first }
    let(:requester) { add_new_user(account) }
    let(:portal) do
      account.portals.create!(
        name: 'Draft mapping portal',
        portal_url: "#{Faker::Internet.domain_name}.com",
        main_portal: false
      )
    end

    def map_workspace_to_portal(workspace)
      WorkspaceSharedSetting.create!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal.id,
        created_by: agent.id
      )
    end

    def stub_accessible_workspaces_for_current_user(*workspaces)
      allow(User.current).to receive(:accessible_workspace_ids).and_return(workspaces.map(&:display_id))
    end

    # test-prof let_it_be runs inside TestProf::BeforeAll before RSpec before(:context), so
    # webmock_helper's stub_fake_services is not registered yet — stub FormServ here first.
    def create_workspace_with_formserv_stub(options)
      stub_fake_services
      create_workspace(options)
    end

    before do
      @account = account
      account.make_current
    end

    describe '#first_mapped_draft_ws_for_agent' do
      let_it_be(:draft_ws) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
      end

      before { map_workspace_to_portal(draft_ws) }

      it 'returns the accessible mapped draft with the lowest position for an agent' do
        agent.make_current
        stub_accessible_workspaces_for_current_user(draft_ws)
        expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_ws)
      end

      it 'returns nil for a requester' do
        requester.make_current
        expect(portal.first_mapped_draft_ws_for_agent).to be_nil
      end

      it 'returns nil when the agent has no accessible workspace matching mapped drafts' do
        agent.make_current
        allow(User.current).to receive(:accessible_workspace_ids).and_return([])
        expect(portal.first_mapped_draft_ws_for_agent).to be_nil
      end

      context 'when multiple draft workspaces are mapped' do
        let_it_be(:draft_lower) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
        end
        let_it_be(:draft_higher) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
        end

        before do
          map_workspace_to_portal(draft_lower)
          map_workspace_to_portal(draft_higher)
          draft_lower.update_column(:position, 1)
          draft_higher.update_column(:position, 5)
          draft_ws.update_column(:position, 3)
          portal.reload
        end

        it 'returns the lowest-position draft among those the agent can access' do
          agent.make_current
          stub_accessible_workspaces_for_current_user(draft_ws, draft_lower, draft_higher)
          expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_lower)
        end

        it 'returns the lowest-position draft when the agent can access only a subset' do
          agent.make_current
          allow(User.current).to receive(:accessible_workspace_ids).and_return([draft_higher.display_id])
          expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_higher)
        end
      end
    end

    describe '#first_mapped_ws' do
      let_it_be(:draft_first) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
      end
      let_it_be(:draft_second) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
      end

      context 'when only draft workspaces are mapped' do
        before do
          draft_second
          draft_first
          draft_first.update_column(:position, 1)
          draft_second.update_column(:position, 2)
          map_workspace_to_portal(draft_first)
          map_workspace_to_portal(draft_second)
          portal.reload
        end

        it 'returns the first draft by position for an agent' do
          agent.make_current
          stub_accessible_workspaces_for_current_user(draft_first, draft_second)
          expect(portal.first_mapped_ws).to eq(draft_first)
        end

        it 'returns nil for a requester' do
          requester.make_current
          expect(portal.first_mapped_ws).to be_nil
        end

        it 'returns nil for an agent who cannot access any mapped draft' do
          agent.make_current
          allow(User.current).to receive(:accessible_workspace_ids).and_return([])
          expect(portal.first_mapped_ws).to be_nil
        end
      end

      context 'when an active workspace is mapped' do
        let_it_be(:active_ws) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr])
        end

        before do
          draft_first
          active_ws
          map_workspace_to_portal(draft_first)
          map_workspace_to_portal(active_ws)
          portal.reload
        end

        it 'returns the active workspace even for a requester' do
          requester.make_current
          expect(portal.first_mapped_ws).to eq(active_ws)
        end
      end
    end

    describe '#first_mapped_draft_it_like_ws_for_agent' do
      let_it_be(:it_draft) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it])
      end

      before do
        allow(portal).to receive(:primary_workspace_mapped?).and_return(false)
        map_workspace_to_portal(it_draft)
        portal.reload
      end

      it 'returns the accessible mapped IT-like draft with the lowest position for an agent' do
        agent.make_current
        stub_accessible_workspaces_for_current_user(it_draft)
        expect(portal.first_mapped_draft_it_like_ws_for_agent).to eq(it_draft)
      end

      it 'returns nil for a requester' do
        requester.make_current
        expect(portal.first_mapped_draft_it_like_ws_for_agent).to be_nil
      end

      context 'when multiple IT-like drafts are mapped' do
        let_it_be(:it_draft_lower) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it])
        end
        let_it_be(:it_draft_higher) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it])
        end

        before do
          map_workspace_to_portal(it_draft_lower)
          map_workspace_to_portal(it_draft_higher)
          it_draft.update_column(:position, 2)
          it_draft_lower.update_column(:position, 1)
          it_draft_higher.update_column(:position, 5)
          portal.reload
        end

        it 'returns the draft with the lowest position' do
          agent.make_current
          stub_accessible_workspaces_for_current_user(it_draft, it_draft_lower, it_draft_higher)
          expect(portal.first_mapped_draft_it_like_ws_for_agent).to eq(it_draft_lower)
        end
      end

      it 'returns nil when the agent has no accessible workspace matching mapped drafts' do
        agent.make_current
        allow(User.current).to receive(:accessible_workspace_ids).and_return([])
        expect(portal.first_mapped_draft_it_like_ws_for_agent).to be_nil
      end
    end

    describe '#first_mapped_it_like_ws' do
      let_it_be(:it_draft) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it])
      end

      before do
        allow(portal).to receive(:primary_workspace_mapped?).and_return(false)
      end

      context 'when only IT-like draft workspaces are mapped' do
        before do
          map_workspace_to_portal(it_draft)
          portal.reload
        end

        it 'returns the draft for an agent' do
          agent.make_current
          stub_accessible_workspaces_for_current_user(it_draft)
          expect(portal.first_mapped_it_like_ws).to eq(it_draft)
        end

        it 'returns nil for a requester' do
          requester.make_current
          expect(portal.first_mapped_it_like_ws).to be_nil
        end

        it 'returns nil for an agent who cannot access the mapped draft' do
          agent.make_current
          allow(User.current).to receive(:accessible_workspace_ids).and_return([])
          expect(portal.first_mapped_it_like_ws).to be_nil
        end
      end

      context 'when an IT-like active workspace is mapped' do
        let_it_be(:it_active) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
        end

        before do
          map_workspace_to_portal(it_draft)
          map_workspace_to_portal(it_active)
          portal.reload
        end

        it 'returns the active workspace even for a requester' do
          requester.make_current
          expect(portal.first_mapped_it_like_ws).to eq(it_active)
        end
      end
    end

    describe '#atleast_one_accessible_ws_mapped?' do
      context 'when only draft workspaces are mapped' do
        let_it_be(:draft_first) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr])
        end

        before do
          map_workspace_to_portal(draft_first)
          portal.reload
        end

        it 'is false for a requester' do
          requester.make_current
          expect(portal.atleast_one_accessible_ws_mapped?).to be(false)
        end

        it 'is true for an agent who can access a mapped draft' do
          agent.make_current
          stub_accessible_workspaces_for_current_user(draft_first)
          expect(portal.atleast_one_accessible_ws_mapped?).to be(true)
        end
      end

      context 'when an active workspace is mapped' do
        let_it_be(:active_ws) do
          @account.make_current
          create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr])
        end

        before do
          map_workspace_to_portal(active_ws)
          portal.reload
        end

        it 'is true for a requester' do
          requester.make_current
          expect(portal.atleast_one_accessible_ws_mapped?).to be(true)
        end
      end
    end

    describe '#atleast_one_accessible_it_like_ws_mapped?' do
      let_it_be(:it_active) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
      end
      let_it_be(:hr_active) do
        @account.make_current
        create_workspace_with_formserv_stub(primary: false, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr])
      end

      before do
        allow(portal).to receive(:primary_workspace_mapped?).and_return(false)
      end

      context 'when only non-IT-like active workspaces are mapped' do
        before do
          map_workspace_to_portal(hr_active)
          portal.reload
        end

        it 'is false for a requester' do
          requester.make_current
          expect(portal.atleast_one_accessible_it_like_ws_mapped?).to be(false)
        end
      end

      context 'when an IT-like active workspace is mapped' do
        before do
          map_workspace_to_portal(it_active)
          portal.reload
        end

        it 'is true for a requester' do
          requester.make_current
          expect(portal.atleast_one_accessible_it_like_ws_mapped?).to be(true)
        end
      end
    end
  end

  describe 'ITSM multi-portal folder unmap and cert guards' do
    include SolutionsHelper

    before do
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    end

    it 'backup_changes captures solution folder ids linked to the portal' do
      account = create_test_account
      account.enable_esm_multiple_portals_itsm!
      account.make_current
      portal = account.portals.create!(
        name: "portal-unmap-#{SecureRandom.hex(4)}",
        portal_url: "#{Faker::Internet.domain_word}.example.com",
        main_portal: false,
        preferences: {}
      )
      category = create_category(is_default: false)
      folder = create_folder(
        name: "fld-unmap-#{SecureRandom.hex(4)}",
        description: 'd',
        visibility: 1,
        category_id: category.id
      )
      folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific], workspace_id: category.workspace_id)
      folder.portal_ids = [portal.id]
      folder.save!(validate: false)

      portal.send(:backup_changes)
      expect(portal.instance_variable_get(:@preserved_folder_before_destroy)).to include(folder.id)
    end

    it 'does not enqueue folder unmap worker when esm_multiple_portals_itsm? is false' do
      account = create_test_account
      account.make_current
      portal = account.portals.build(account_id: account.id)
      allow(Account.current).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue)
      portal.instance_variable_set(:@preserved_folder_before_destroy, [1])
      portal.send(:enqueue_folder_portal_access_unmap_worker)
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, anything)
    end

    it 'enqueues UnmapPortalWorker when ITSM multi-portal is on and folder ids are present' do
      account = create_test_account
      account.make_current
      portal = account.portals.build(account_id: account.id)
      allow(Account.current).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      portal.instance_variable_set(:@preserved_folder_before_destroy, [7, 8])
      portal.send(:enqueue_folder_portal_access_unmap_worker)
      expect(SidekiqWorker).to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, { folder_ids: [7, 8] })
    end

    it 'delete_cert skips FCM delete when URL uses base host and multiple portals ITSM is enabled' do
      account = create_test_account
      account.make_current
      portal = account.portals.build(account_id: account.id)
      base_host = Helpdesk::HOST[Rails.env.to_sym]
      portal.instance_variable_set(:@old_object, double(portal_url: "subdomain.#{base_host}"))
      allow(portal).to receive(:account).and_return(account)
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      portal.send(:delete_cert)
      expect(SidekiqWorker).not_to have_received(:enqueue).with(FcmWorker, anything)
    end

  end

  describe '.make_current_from_request_host!' do
    let(:account) { create_test_account }

    before { described_class.reset_current }

    after { described_class.reset_current }

    it 'returns when account is blank' do
      described_class.make_current_from_request_host!(nil, 'example.com')
      expect(described_class.current).to be_nil
    end

    it 'returns when host is blank' do
      described_class.make_current_from_request_host!(account, '')
      expect(described_class.current).to be_nil
    end

    it 'sets current portal from fetch_by_url when that portal belongs to the account' do
      host = "portal-host-#{SecureRandom.hex(4)}.example.com"
      portal = account.portals.first
      allow(described_class).to receive(:fetch_by_url).with(host).and_return(portal)

      described_class.make_current_from_request_host!(account, host)

      expect(described_class.current).to eq(portal)
    end

    it 'sets main portal current when host matches account full domain and SET_CURRENT_PORTAL redis key exists' do
      host = "full-domain-#{SecureRandom.hex(4)}.example.com"
      main_portal = account.main_portal_from_cache

      allow(described_class).to receive(:fetch_by_url).with(host).and_return(nil)
      allow(Account).to receive(:fetch_by_full_domain).with(host).and_return(account)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SET_CURRENT_PORTAL).and_return(true)

      described_class.make_current_from_request_host!(account, host)

      expect(described_class.current).to eq(main_portal)
    end

    it 'does nothing when fetch_by_url portal belongs to a different account' do
      host = "other-#{SecureRandom.hex(4)}.example.com"
      other_portal = instance_double(described_class, account_id: account.id + 999_999)

      allow(described_class).to receive(:fetch_by_url).with(host).and_return(other_portal)
      allow(Account).to receive(:fetch_by_full_domain).with(host).and_return(nil)

      described_class.make_current_from_request_host!(account, host)

      expect(described_class.current).to be_nil
    end

    it 'does nothing when full domain resolves to the account but main portal is missing' do
      host = "no-main-#{SecureRandom.hex(4)}.example.com"

      allow(described_class).to receive(:fetch_by_url).with(host).and_return(nil)
      allow(Account).to receive(:fetch_by_full_domain).with(host).and_return(account)
      allow(account).to receive(:main_portal_from_cache).and_return(nil)

      described_class.make_current_from_request_host!(account, host)

      expect(described_class.current).to be_nil
    end

    it 'does nothing when full domain resolves but SET_CURRENT_PORTAL redis key is absent' do
      host = "no-redis-#{SecureRandom.hex(4)}.example.com"

      allow(described_class).to receive(:fetch_by_url).with(host).and_return(nil)
      allow(Account).to receive(:fetch_by_full_domain).with(host).and_return(account)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SET_CURRENT_PORTAL).and_return(false)

      described_class.make_current_from_request_host!(account, host)

      expect(described_class.current).to be_nil
    end
  end

  describe '#portal_scoped_workspace_display_ids' do
    let(:account) { create_test_account }
    let(:portal) { account.portals.first }

    before { account.make_current }

    it 'returns every workspace display_id when all workspaces are mapped' do
      allow(portal).to receive(:all_workspaces_mapped?).and_return(true)

      expect(portal.portal_scoped_workspace_display_ids).to eq(Workspace.pluck(:display_id))
    end

    it 'returns workspace_display_ids when not all workspaces are mapped' do
      allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
      allow(portal).to receive(:workspace_display_ids).and_return([42, 43])

      expect(portal.portal_scoped_workspace_display_ids).to eq([42, 43])
    end
  end
end
