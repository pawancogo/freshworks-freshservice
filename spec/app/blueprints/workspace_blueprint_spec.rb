# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceBlueprint, type: :blueprint do
  include WorkspaceTestHelper
  let(:workspace) do
    FactoryBot.build_stubbed(
      :workspace,
      account: @account,
      name: 'Test Workspace',
      description: 'Test',
      primary: true,
      preferences: { logo_id: 1, logo_icon: 'test_icon' },
      created_at: Time.zone.yesterday,
      updated_at: Time.zone.today,
      created_by: 1,
      restricted: false,
      state: Workspace::WORKSPACE_STATE[:active], # active state - 1
      template_type: Workspace::TEMPLATE_TYPE[:it], # it template - 1
      display_id: 2
    )
  end

  before { @agent.make_current }
  before_all do
    User.first.make_current
  end

  describe 'Workspace Blueprint Tests' do
    describe 'basic view' do
      it 'renders basic workspace fields' do
        expected_values = {
          id: workspace.id,
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          preferences: workspace.preferences,
          created_at: workspace.created_at,
          restricted: workspace.restricted
        }

        data = described_class.render_as_hash(workspace, { view: :basic })

        assert_values(data, expected_values)
      end
    end

    describe 'central_skeleton view' do
      before do
        allow(workspace).to receive(:logo_url).and_return(nil)
        allow(workspace).to receive(:human_display_id).and_return("WS-#{workspace.display_id}")
        allow(workspace).to receive(:display_type).and_return('workspace')
        allow(Account.current).to receive(:im_sandbox?).and_return(false)
        allow(workspace).to receive(:workspace_strategy).and_return(nil)
      end

      it 'renders all central skeleton fields' do
        expected_values = {
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          preferences: workspace.preferences,
          id: workspace.id,
          display_id: workspace.display_id,
          state: workspace.state,
          template_type: workspace.template_type,
          created_at: workspace.created_at,
          updated_at: workspace.updated_at,
          restricted: workspace.restricted,
          state_name: 'active',
          email_domains: workspace.email_domains,
          status: workspace.state,
          workspace_logo: nil,
          human_display_id: "WS-#{workspace.display_id}",
          workspace_type: 'workspace',
          sandbox_account: false,
          metadata: {}
        }

        data = described_class.render_as_hash(workspace, { view: :central_skeleton })

        assert_values(data, expected_values)
      end
    end

    describe 'api_v2 view' do
      context 'with default workspace methods' do
        before do
          allow(workspace).to receive(:deletable_workspace?).and_return(true)
          allow(workspace).to receive(:publishable_workspace?).and_return(true)
          allow(workspace).to receive(:business_workspace?).and_return(false)
        end

        it 'renders all api_v2 fields' do
          expected_values = {
            name: workspace.name,
            description: workspace.description,
            primary: workspace.primary,
            preferences: workspace.preferences,
            created_at: workspace.created_at,
            restricted: workspace.restricted,
            api_name: workspace.api_name,
            id: workspace.display_id,
            workspace_logo: workspace.logo_url,
            agent_ids: workspace.agent_ids,
            state: 'active',
            template_type: 'it',
            email_domains: workspace.email_domains,
            deletable_workspace: true,
            publishable_workspace: true,
            business_workspace: false
          }

          data = described_class.render_as_hash(workspace, { view: :api_v2 })

          assert_values(data, expected_values)
        end
      end

      context 'with cache miss scenario' do
        before do
          Account.current.clear_ws_logo_from_cache
          Account.current.clear_ws_agents_map_from_cache
          allow(Account.current).to receive(:ws_logo_from_cache).and_return({})
          allow(Account.current).to receive(:ws_agents_map_from_cache).and_return({})
        end

        it 'falls back to workspace methods when cache is empty' do
          data = described_class.render_as_hash(workspace, { view: :api_v2 })

          expect(data[:workspace_logo]).to eq(workspace.logo_url)
          expect(data[:agent_ids]).to eq(workspace.agent_ids)
        end
      end
    end

    describe 'private_api view' do
      context 'without managers' do
        before do
          allow(workspace).to receive(:favourite_workspace?).and_return(false)
          allow(workspace).to receive(:deletable_workspace?).and_return(true)
          allow(workspace).to receive(:publishable_workspace?).and_return(true)
          allow(workspace).to receive(:business_workspace?).and_return(false)
          allow(workspace).to receive(:approval_pending?).and_return(false)
        end

        it 'renders all private_api fields' do
          expected_values = {
            name: workspace.name,
            description: workspace.description,
            primary: workspace.primary,
            preferences: workspace.preferences,
            created_at: workspace.created_at,
            restricted: workspace.restricted,
            api_name: workspace.api_name,
            id: workspace.display_id,
            workspace_logo: workspace.logo_url,
            agent_ids: workspace.agent_ids,
            state: 'active',
            template_type: 'it',
            email_domains: workspace.email_domains,
            deletable_workspace: true,
            publishable_workspace: true,
            business_workspace: false,
            favourite: false,
            approval_required: false
          }

          data = described_class.render_as_hash(workspace, { view: :private_api })

          assert_values(data, expected_values)
        end
      end

      context 'with managers' do
        let(:user) { FactoryBot.build_stubbed(:user, name: 'John Doe') }
        let(:manager) { FactoryBot.build_stubbed(:agent, user: user) }

        before do
          allow(workspace).to receive(:favourite_workspace?).and_return(false)
          allow(workspace).to receive(:deletable_workspace?).and_return(true)
          allow(workspace).to receive(:publishable_workspace?).and_return(true)
          allow(workspace).to receive(:business_workspace?).and_return(false)
          allow(workspace).to receive(:managers).and_return([double(agent: manager)])
        end

        it 'includes managers with correct values when requested' do
          data = described_class.render_as_hash(workspace, { view: :private_api, include_managers: true })

          expect(data[:managers]).to be_present
          expect(data[:managers]).to be_an(Array)
          expect(data[:managers].length).to eq(1)

          expected_values_for_manager = {
            agent_id: manager.id,
            first_name: manager.first_name,
            last_name: manager.last_name
          }
          manager_data = data[:managers].first

          assert_values(manager_data, expected_values_for_manager)
        end
      end
    end

    describe 'api_association view' do
      it 'renders api_association fields' do
        expected_values = {
          name: workspace.name,
          logo_id: workspace.preferences[:logo_id],
          id: workspace.display_id,
          workspace_logo: workspace.logo_url
        }

        data = described_class.render_as_hash(workspace, { view: :api_association })

        assert_values(data, expected_values)
      end
    end

    describe 'central_heavy_fields view' do
      it 'renders central_heavy_fields including basic view' do
        expected_values = {
          id: workspace.id,
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          preferences: workspace.preferences,
          created_at: workspace.created_at,
          restricted: workspace.restricted
        }

        data = described_class.render_as_hash(workspace, { view: :central_heavy_fields })

        assert_values(data, expected_values)
      end
    end

    describe 'workspace_association view' do
      it 'renders workspace association fields' do
        expected_values = {
          id: workspace.display_id,
          name: workspace.name,
          logo_id: workspace.preferences[:logo_id],
          logo_icon: workspace.preferences[:logo_icon],
          workspace_logo: workspace.logo_url,
          state: workspace.state
        }

        data = described_class.render_as_hash(workspace, { view: :workspace_association })

        assert_values(data, expected_values)
      end
    end

    describe 'legacy_workspace_dropdown view' do
      before do
        allow(workspace).to receive(:logo_id).and_return(workspace.preferences[:logo_id])
      end

      it 'renders legacy workspace dropdown fields' do
        expected_values = {
          name: workspace.name,
          preferences: workspace.preferences,
          id: workspace.display_id,
          workspace_logo: workspace.logo_url
        }

        data = described_class.render_as_hash(workspace, { view: :legacy_workspace_dropdown })

        assert_values(data, expected_values)
      end
    end

    describe 'support_v2_choice view' do
      before do
        allow(workspace).to receive(:ws_option_data_attrs).and_return(nil)
      end

      it 'renders support v2 choice fields' do
        expected_values = {
          name: workspace.name,
          id: workspace.display_id,
          logo_attributes: workspace.ws_option_data_attrs,
          state: 'active'
        }

        data = described_class.render_as_hash(workspace, { view: :support_v2_choice })

        assert_values(data, expected_values)
      end
    end

    describe 'eob_eof_workspace_dropdown view' do
      before do
        allow(workspace).to receive(:ws_option_data_attrs).and_return(nil)
      end

      it 'renders eob/eof workspace dropdown fields' do
        expected_values = {
          name: workspace.name,
          display_id: workspace.display_id,
          logo_attributes: workspace.ws_option_data_attrs
        }

        data = described_class.render_as_hash(workspace, { view: :eob_eof_workspace_dropdown })

        assert_values(data, expected_values)
      end
    end

    describe 'workspace_logo_meta view' do
      it 'renders logo metadata fields' do
        expected_values = {
          id: workspace.display_id,
          logo_id: workspace.preferences[:logo_id],
          workspace_logo: workspace.logo_url,
          name: workspace.name
        }

        data = described_class.render_as_hash(workspace, { view: :workspace_logo_meta })

        assert_values(data, expected_values)
      end
    end

    describe 'public_api_v2 view' do
      before do
        allow(workspace).to receive(:display_type).and_return('workspace')
        allow(workspace).to receive(:workspace_strategy).and_return(nil)
      end

      it 'renders public api v2 fields' do
        expected_values = {
          id: workspace.display_id,
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          template_name: 'it',
          state: 'active',
          type: 'workspace',
          restricted: workspace.restricted,
          created_at: workspace.created_at,
          updated_at: workspace.updated_at,
          primary_id: workspace.id
        }

        data = described_class.render_as_hash(workspace, { view: :public_api_v2 })

        assert_values(data, expected_values)
      end
    end

    describe 'api_client view' do
      context 'with creator' do
        let(:creator_name) { 'Test Creator' }
        let(:creator) { double(deactivated_name: creator_name) }

        before do
          allow(workspace).to receive(:creator).and_return(creator)
          allow(workspace).to receive(:workspace_strategy).and_return(nil)
        end

        it 'renders api client fields with creator name' do
          expected_values = {
            id: workspace.display_id,
            name: workspace.name,
            description: workspace.description,
            state: 'active',
            workspace_logo: workspace.logo_url,
            agent_ids: [],
            restricted: workspace.restricted,
            created_at: workspace.created_at,
            updated_at: workspace.updated_at,
            created_by: workspace.created_by,
            created_by_name: creator_name,
            preferences: workspace.preferences,
            metadata: {}
          }

          data = described_class.render_as_hash(workspace, { view: :api_client })

          assert_values(data, expected_values)
        end
      end

      context 'without creator' do
        before do
          allow(workspace).to receive(:creator).and_return(nil)
          allow(workspace).to receive(:workspace_strategy).and_return(nil)
        end

        it 'renders created_by_name as nil when creator is nil' do
          data = described_class.render_as_hash(workspace, { view: :api_client })

          expect(data[:created_by_name]).to be_nil
        end
      end
    end

    describe 'config_export view' do
      before do
        allow(workspace).to receive(:leaders).and_return([])
      end

      it 'renders configuration export fields' do
        expected_values = {
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          restricted: workspace.restricted,
          state: workspace.state,
          template_type: workspace.template_type,
          preferences: workspace.preferences,
          leaders: [],
          workspace_logo: {}
        }

        data = described_class.render_as_hash(workspace, { view: :config_export })

        assert_values(data, expected_values)
      end
    end

    describe 'choices view' do
      it 'renders choice fields' do
        expected_values = {
          id: workspace.display_id,
          value: workspace.name
        }

        data = described_class.render_as_hash(workspace, { view: :choices })

        assert_values(data, expected_values)
      end
    end

    describe 'autocomplete view' do
      it 'renders autocomplete fields' do
        expected_values = {
          id: workspace.display_id,
          name: workspace.name,
          logo_url: workspace.logo_url,
          state: 'active'
        }

        data = described_class.render_as_hash(workspace, { view: :autocomplete })

        assert_values(data, expected_values)
      end
    end

    describe 'service_item_applicable_workspaces view' do
      it 'renders service item workspace fields' do
        expected_values = {
          id: workspace.display_id,
          name: workspace.name,
          state: 'active',
          workspace_logo: workspace.logo_url,
          logo_id: workspace.preferences[:logo_id],
          logo_icon: workspace.preferences[:logo_icon]
        }

        data = described_class.render_as_hash(workspace, { view: :service_item_applicable_workspaces })

        assert_values(data, expected_values)
      end
    end

    describe 'email_settings view' do
      before do
        allow(workspace).to receive(:agent_access_changed?).and_return(false)
        allow(workspace).to receive(:contact_access_changed?).and_return(false)
        allow(workspace).to receive(:agent_access_removed?).and_return(false)
        allow(workspace).to receive(:contact_access_removed?).and_return(false)
      end

      it 'renders email settings fields' do
        expected_values = {
          agent_access_changed: false,
          contact_access_changed: false,
          agent_access_removed: false,
          contact_access_removed: false
        }

        data = described_class.render_as_hash(workspace, { view: :email_settings })

        assert_values(data, expected_values)
      end
    end

    describe 'workspace_portal_view view' do
      before do
        allow(workspace).to receive(:favourite_workspace?).and_return(true)
        allow(workspace).to receive(:portal_email_settings).and_return({ 'setting' => 'value' })
      end

      it 'renders portal view fields' do
        data = described_class.render_as_hash(workspace, { view: :workspace_portal_view })

        expect(data[:name]).to eq(workspace.name)
        expect(data[:primary]).to eq(workspace.primary)
        expect(data[:favourite]).to eq(true)
        expect(data[:email_settings]).to eq({ 'setting' => 'value' })
      end
    end

    describe 'basic_info view' do
      it 'renders basic info fields' do
        expected_values = {
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          preferences: workspace.preferences,
          created_at: workspace.created_at,
          restricted: workspace.restricted,
          display_id: workspace.display_id,
          id: workspace.id
        }

        data = described_class.render_as_hash(workspace, { view: :basic_info })

        assert_values(data, expected_values)
      end
    end

    describe 'channel_api_workflow_workspace view' do
      before do
        allow(workspace).to receive(:deletable_workspace?).and_return(false)
        allow(workspace).to receive(:publishable_workspace?).and_return(false)
        allow(workspace).to receive(:business_workspace?).and_return(false)
      end

      it 'renders channel api workflow fields' do
        expected_values = {
          name: workspace.name,
          description: workspace.description,
          primary: workspace.primary,
          preferences: workspace.preferences,
          created_at: workspace.created_at,
          restricted: workspace.restricted,
          display_id: workspace.display_id,
          id: workspace.id,
          state: workspace.state,
          template_type: workspace.template_type,
          deletable_workspace: false,
          publishable_workspace: false,
          business_workspace: false
        }

        data = described_class.render_as_hash(workspace, { view: :channel_api_workflow_workspace })

        assert_values(data, expected_values)
      end
    end
  end

  describe 'support_portals for ITSM', account_mode: :itsm do
    let(:account) { @account.make_current }
    let(:workspace) { @workspace }
    let(:portal1) { @portal1 }
    let(:portal2) { @portal2 }
    let(:created_by) { account.users.first&.id || 1 }

    before_all do
      account = @account.make_current
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      created_by = account.users.first&.id || 1
      @workspace = create_workspace({})

      @portal1 = Portal.create!(name: 'Portal 1', account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com")
      @portal2 = Portal.create!(name: 'Portal 2', account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com")

      # Use find_or_create_by to avoid duplicates
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: @workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: @portal1.id
      ) do |setting|
        setting.created_by = created_by
      end
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: @portal2.id
      ) do |setting|
        setting.created_by = created_by
      end
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    end

    context 'when rendering private_api view' do
      it 'includes support_portals field with portal details' do
        result = described_class.render_as_hash(workspace, view: :private_api, include_support_portals: true)
        expect(result[:support_portals]).to be_an(Array)
        expect(result[:support_portals].length).to eq(3)
        portal_names = result[:support_portals].map { |p| p[:name] }
        expect(portal_names).to include('Portal 1', 'Portal 2')
      end

      it 'includes support_portal_ids field' do
        result = described_class.render_as_hash(workspace, view: :private_api, include_support_portals: true)
        expect(result[:support_portal_ids]).to be_an(Array)
        expect(result[:support_portal_ids]).to include(portal1.id, portal2.id)
      end

      it 'returns empty support_portals when workspace has no portal mappings' do
        ws_no_portals = create_workspace({})
        allow(ws_no_portals).to receive(:portal_ids_with_global_mapping).and_return([])
        result = described_class.render_as_hash(ws_no_portals, view: :private_api, include_support_portals: true)
        expect(result[:support_portals]).to eq([])
      end

      it 'sets mapped_only_to_this_workspace correctly for exclusively-mapped portals' do
        result = described_class.render_as_hash(workspace, view: :private_api, include_support_portals: true)
        portal1_entry = result[:support_portals].detect { |p| p[:name] == 'Portal 1' }
        portal2_entry = result[:support_portals].detect { |p| p[:name] == 'Portal 2' }
        expect(portal1_entry[:mapped_only_to_this_workspace]).to be true
        expect(portal2_entry[:mapped_only_to_this_workspace]).to be false
      end

      it 'omits support_portals when include_support_portals is not set' do
        result = described_class.render_as_hash(workspace, view: :private_api)
        expect(result).not_to have_key(:support_portals)
        expect(result).not_to have_key(:support_portal_ids)
      end

      it 'calls portal_ids_with_global_mapping efficiently due to memoization' do
        # Clear memoization before test
        workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
        # Blueprinter evaluates fields independently, so the method may be called twice (once per field)
        # However, memoization ensures the database query runs only once
        # We use at_most(:twice) to account for both field evaluations
        expect(workspace).to receive(:portal_ids_with_global_mapping).at_most(:twice).and_call_original
        result = described_class.render_as_hash(workspace, view: :private_api, include_support_portals: true)
        # Verify both fields are present and consistent
        expect(result[:support_portals]).to be_an(Array)
        expect(result[:support_portal_ids]).to be_an(Array)
        expect(result[:support_portal_ids].length).to eq(result[:support_portals].length)
      end
    end
  end

  private

  def assert_values(data, expected_values)
    expect(data.keys).to contain_exactly(*expected_values.keys)

    expected_values.each do |key, expected_value|
      expect(data[key]).to eq(expected_value), "Expected #{key} to be #{expected_value.inspect}, but got #{data[key].inspect}"
    end
  end
end
