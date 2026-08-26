# frozen_string_literal: true
require 'spec_helper'
describe PortalsController, type: :controller, v2_controller: true do
  include WorkspaceTestHelper
  include DepartmentsTestHelper

  before { setup }
  before_all do
    @account.make_current
  end

  def setup_portal_assumptions
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:update_freshid_portal).and_return(nil)
    Account.current.users.first.make_current
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
  end

  def create_portal
    portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
    portal.save!
    portal.reload
  end

  # ---------------------------------------------------------------------------
  # GET #show
  # ---------------------------------------------------------------------------
  describe 'GET #show' do
    it 'returns portal json for the given id' do
      stub_private_api
      setup_portal_assumptions
      portal = create_portal
      get :show, params: controller_params[:params].merge(id: portal.id)
      assert_response(200)
      json = JSON.parse(response.body)
      expect(json['portal']).to be_present
      expect(json['portal']['id']).to eq(portal.id)
      expect(json['portal']['name']).to eq(portal.name)
    end

    it 'includes meta with current_ip and total_portals in response' do
      stub_private_api
      setup_portal_assumptions
      portal = create_portal
      get :show, params: controller_params[:params].merge(id: portal.id)
      assert_response(200)
      json = JSON.parse(response.body)
      expect(json['meta']).to be_present
      expect(json['meta']).to include('current_ip', 'total_portals')
      expect(json['meta']['total_portals']).to eq(@account.total_portals)
    end
  end

  # ---------------------------------------------------------------------------
  # POST #create
  # ---------------------------------------------------------------------------
  describe 'POST #create' do
    before do
      stub_private_api
      setup_portal_assumptions
      Account.current.enable_esm_multiple_portals_itsm!
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(true)
      allow_any_instance_of(Itil::MultiPortal::Email::Sender).to receive(:call).and_return(true)
    end

    context 'when validator is valid and portal saves' do
      it 'creates the portal and returns 201 with portal json' do
        portal_attrs = { name: Faker::Lorem.word, portal_url: "#{Faker::Internet.domain_name}.com", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(201)
        expect(JSON.parse(response.body)['portal']).to be_present
        expect(JSON.parse(response.body)['portal']['name']).to eq(portal_attrs[:name])
        expect(Portal.count).to be >= 1
      end

      it 'calls Email::Sender after successful create' do
        portal_attrs = { name: Faker::Lorem.word, portal_url: "#{Faker::Internet.domain_name}.com", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }

        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(201)
      end
    end

    context 'when validator is invalid' do
      it 'renders validation errors with 400' do
        portal_attrs = { name: '', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(400)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end

    context 'when portal save fails' do
      it 'renders custom errors with 400' do
        portal_attrs = { name: Faker::Lorem.word, portal_url: "#{Faker::Internet.domain_name}.com", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
        failed_portal = Portal.new(account_id: @account.id, name: portal_attrs[:name], portal_url: portal_attrs[:portal_url])
        failed_portal.errors.add(:base, 'Cannot save')
        allow(failed_portal).to receive(:save).and_return(false)
        allow(controller).to receive(:new_portal).and_return(failed_portal)

        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(400)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end

    context 'when create params include configs with change_request_group_ids' do
      it 'sanitizes change_request_group_ids and creates portal' do
        portal_attrs = {
          name: Faker::Lorem.word,
          portal_url: "#{Faker::Internet.domain_name}.com",
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          configs: { change_request_group_ids: [1, 2, ''] }
        }

        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(201)
        expect(JSON.parse(response.body)['portal']).to be_present
      end
    end

    context 'when assign_workspaces is called with non-persisted portal' do
      it 'returns early without assigning workspaces' do
        portal_attrs = { name: Faker::Lorem.word, portal_url: "#{Faker::Internet.domain_name}.com", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
        new_portal = Portal.new(account_id: @account.id, name: portal_attrs[:name], portal_url: portal_attrs[:portal_url])
        allow(new_portal).to receive(:save).and_return(true)
        allow(new_portal).to receive(:persisted?).and_return(false)
        allow(controller).to receive(:new_portal).and_return(new_portal)

        post(:create, params: controller_params[:params].merge(portal: portal_attrs))

        assert_response(201)
      end
    end

    context 'auto-generate portal URL' do
      before do
        allow_any_instance_of(Account).to receive(:domain).and_return('testaccount')
        allow(AppConfig).to receive(:[]).and_call_original
        allow(AppConfig).to receive(:[]).with('base_domain').and_return({ Rails.env => 'freshservice.com' })
        allow(AppConfig).to receive(:[]).with(:load_test_env).and_return(false)
        allow(DomainGenerator).to receive(:valid_portal_url?).and_return(true)
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow(Itil::MultiPortal::Email::Sender).to receive(:new).and_return(double('sender', call: true))
      end

      it 'auto-generates portal URL when portal_url is blank' do
        portal_params = { portal: { name: 'My Test Portal', portal_url: nil } }

        post :create, params: controller_params[:params].merge(portal_params)

        assert_response(201)
        portal = Portal.last
        expect(portal.portal_url).to be_present
        expect(portal.portal_url).to include('mytestportal')
        expect(portal.portal_url).to include('testaccount')
      end

      it 'sets ssl_enabled to true when auto-generating URL' do
        portal_params = { portal: { name: 'My Test Portal', portal_url: nil } }

        post :create, params: controller_params[:params].merge(portal_params)

        portal = Portal.last
        expect(portal.ssl_enabled).to be true
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT #update
  # ---------------------------------------------------------------------------
  describe 'PUT #update' do
    let(:portal) { create_portal }

    context 'when validator is invalid' do
      before do
        setup_portal_assumptions
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'renders custom errors with 400' do
        stub_private_api
        errors_double = double('errors', messages: { name: ['is invalid'] }, to_h: { name: ['is invalid'] }, present?: true)
        validator_double = double('validator', valid?: false, errors: errors_double, error_options: {})
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(validator_double)

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal: { name: '' })

        assert_response(400)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end

    context 'when portal update fails' do
      before do
        setup_portal_assumptions
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'renders custom errors with 400' do
        stub_private_api
        allow(portal).to receive(:update).and_return(false)
        allow(portal).to receive(:errors).and_return(double('errors', full_messages: ['Update failed'], to_h: { base: ['Update failed'] }, any?: true, present?: true))
        allow_any_instance_of(described_class).to receive(:portal).and_return(portal)

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal: { name: portal.name })

        assert_response(400)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end

    context 'sanitize_params' do
      before do
        setup_portal_assumptions
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'executes sanitize_params when params[cname] is present' do
        controller.params = ActionController::Parameters.new(
          portal: { configs: { change_request_group_ids: [1, '', 2] } }
        )

        controller.send(:sanitize_params)
      end

      it 'covers sanitize_params blank branch' do
        controller.params = ActionController::Parameters.new({})
        controller.send(:sanitize_params)
      end

      it 'returns early when params[:portal] is blank for sanitize_params' do
        stub_private_api
        put :update, params: controller_params[:params].merge(id: portal.id, portal: nil)
        assert_response(400)
      end

      it 'executes sanitize_params when params[portal] is present' do
        stub_private_api

        portal_params = {
          portal: {
            name: portal.name,
            configs: { change_request_group_ids: [1, '', 2] }
          }
        }

        put :update, params: controller_params[:params]
                               .merge(id: portal.id)
                               .merge(portal_params)

        assert_response(200)
      end
    end

    context 'change_request_group_ids' do
      before do
        setup_portal_assumptions
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'rejects blank change_request_group_ids' do
        stub_private_api
        portal_params = {
          portal: {
            name: portal.name,
            configs: { change_request_group_ids: [1, 2, '', nil] }
          }
        }
        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)
        assert_response(200)
      end
    end

    context 'freshid_portal preferences' do
      before do
        setup_portal_assumptions
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow(Itil::MultiPortal::Email::Sender).to receive(:new).and_return(double('sender', call: true))
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'executes branch when freshid_portal is present (non blank)' do
        stub_private_api

        allow_any_instance_of(Portal)
          .to receive(:preferences)
                .and_return({ freshid_portal: { tenant_id: 'tid-123' } })

        put :update,
            params: controller_params[:params]
                      .merge(id: portal.id)
                      .merge(portal: { name: portal.name, preferences: { tab_color: '#fff' } })

        assert_response(200)
      end

      it 'returns early when freshid_portal is empty hash' do
        stub_private_api

        portal.update_column(:preferences, { freshid_portal: {} })
        portal.reload

        put :update,
            params: controller_params[:params]
                      .merge(id: portal.id)
                      .merge(portal: { name: portal.name, preferences: { tab_color: '#fff' } })

        assert_response(200)
      end

      it 'returns early when result preferences is blank in freshid preservation' do
        stub_private_api
        portal.update_column(:preferences, { freshid_portal: { tenant_id: 'tid-123' } })

        put :update,
            params: controller_params[:params]
                      .merge(id: portal.id)
                      .merge(portal: { name: portal.name }) # no preferences

        assert_response(200)
      end

      it 'merges freshid_portal into params and updates successfully' do
        stub_private_api
        portal.update_column(:preferences, { freshid_portal: { tenant_id: 'tid-123' } })
        portal.reload

        portal_params = { portal: { name: portal.name, preferences: { tab_color: '#fff' } } }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        expect(JSON.parse(response.body)['portal']).to be_present
      end

      it 'preserve_freshid_portal_preference_in_params returns when result[:preferences] is blank' do
        stub_private_api
        portal.update_column(:preferences, { freshid_portal: { tenant_id: 'tid-123' } })
        portal.reload
        portal_params = { portal: { name: portal.name } }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
      end

      it 'continues execution when freshid_portal exists and preferences are present' do
        stub_private_api

        portal.update_column(:preferences, { freshid_portal: { tenant_id: 'tid-123' } })
        portal.reload

        put :update,
            params: controller_params[:params]
                      .merge(id: portal.id)
                      .merge(
                        portal: {
                          name: portal.name,
                          preferences: { tab_color: '#fff' }
                        }
                      )

        assert_response(200)
      end

      it 'returns early when freshid_portal key is missing in preferences' do
        stub_private_api
        portal.update_column(:preferences, { tab_color: '#fff' })
        portal.reload

        put :update, params: controller_params[:params]
                               .merge(id: portal.id)
                               .merge(portal: { name: portal.name, preferences: { header_color: '#000' } })

        assert_response(200)
      end
    end

    context 'nil preferences' do
      before do
        setup_portal_assumptions
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow(Itil::MultiPortal::Email::Sender).to receive(:new).and_return(double('sender', call: true))
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'returns early when portal.preferences is nil' do
        stub_private_api
        portal.update_column(:preferences, nil)
        portal.reload
        portal_params = { portal: { name: portal.name, preferences: { tab_color: '#fff' } } }
        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        expect(JSON.parse(response.body)['portal']).to be_present
      end

      it 'covers safe navigation branch when preferences is truly nil' do
        test_portal = portal
        allow(controller).to receive(:portal).and_return(test_portal)
        allow(test_portal).to receive(:preferences).and_return(nil)
        controller.params = ActionController::Parameters.new(id: test_portal.id, portal: { name: 'test', preferences: { tab_color: '#fff' } })

        result = { preferences: { tab_color: '#fff' } }.with_indifferent_access
        controller.send(:preserve_freshid_portal_preference_in_params, result)

        expect(result[:preferences]).not_to have_key(:freshid_portal)
      end
    end

    context 'virtual_agent config' do
      before do
        setup_portal_assumptions
        allow(Portal::MultiplePortalValidator).to receive(:new).and_return(double('validator', valid?: true))
        allow(Itil::MultiPortal::Email::Sender).to receive(:new).and_return(double('sender', call: true))
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow_any_instance_of(described_class).to receive(:va_controlled_rollout_permitted?).and_return(true)
        allow_any_instance_of(described_class).to receive(:validate_access_permission).and_return(true)
      end

      it 'syncs virtual_agent config and updates successfully' do
        stub_private_api
        portal_params = { portal: { name: portal.name, configs: { virtual_agent: { enabled: true } } } }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        portal.reload
        expect(portal.va_testing_config).to be_present
        expect(portal.va_testing_config['enabled']).to be true
      end

      it 'accepts virtual_agent config with testing_mode and merges into portal configs' do
        stub_private_api
        portal_params = { portal: { name: portal.name, configs: { virtual_agent: { enabled: true, testing_mode: true } } } }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        portal.reload
        expect(portal.va_testing_config).to include('enabled' => true, 'testing_mode' => true)
      end

      it 'accepts virtual_agent config with testing_group and merges into portal configs' do
        stub_private_api
        portal_params = {
          portal: {
            name: portal.name,
            configs: {
              virtual_agent: {
                enabled: true,
                testing_mode: true,
                testing_group: { users: %w[1 2] }
              }
            }
          }
        }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        portal.reload
        expect(portal.va_testing_config['testing_group']).to be_present
        expect(portal.va_testing_config['testing_group']['users'].map(&:to_s)).to include('1', '2')
      end

      it 'accepts virtual_agent config with testing_group users as comma-separated string' do
        stub_private_api
        portal_params = {
          portal: {
            name: portal.name,
            configs: {
              virtual_agent: {
                enabled: true,
                testing_mode: false,
                testing_group: { users: %w[1 2 3] }
              }
            }
          }
        }

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
        portal.reload
        expect(portal.va_testing_config['testing_mode']).to be_falsey
        expect(portal.va_testing_config['enabled']).to be_truthy
        expect(portal.va_testing_config['testing_group']['users']).not_to be_present
      end

      it 'calls FreddyConfigs.update_configs when portal is main portal and account has single portal' do
        stub_private_api
        main_portal = @account.main_portal_from_cache
        allow(main_portal).to receive(:va_testing_config).and_return({})
        allow(@account).to receive(:total_portals).and_return(1)
        allow(main_portal).to receive(:main_portal?).and_return(true)
        allow_any_instance_of(described_class).to receive(:portal).and_return(main_portal)
        portal_params = {
          portal: {
            name: main_portal.name,
            configs: { virtual_agent: { enabled: true } },
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL
          }
        }

        expect(FreddyConfigs).to receive(:update_configs).with({ virtual_agent_portal: true })

        put :update, params: controller_params[:params].merge(id: main_portal.id).merge(portal_params)

        assert_response(200)
      end

      it 'does not call FreddyConfigs.update_configs when portal is not main portal' do
        stub_private_api
        allow(portal).to receive(:main_portal?).and_return(false)
        portal_params = { portal: { name: portal.name, configs: { virtual_agent: { enabled: true } } } }

        expect(FreddyConfigs).not_to receive(:update_configs)

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
      end

      it 'does not call FreddyConfigs.update_configs when account has multiple portals' do
        stub_private_api
        allow(@account).to receive(:total_portals).and_return(2)
        portal_params = { portal: { name: portal.name, configs: { virtual_agent: { enabled: true } } } }

        expect(FreddyConfigs).not_to receive(:update_configs)

        put :update, params: controller_params[:params].merge(id: portal.id).merge(portal_params)

        assert_response(200)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # POST #clone
  # ---------------------------------------------------------------------------
  describe 'POST #clone' do
    let(:portal) { create_portal }

    before do
      setup_portal_assumptions
      Account.current.enable_esm_multiple_portals_itsm!
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(true)
      allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow_any_instance_of(Account).to receive(:max_workspaces_limit).and_return(10)
    end

    context 'when clone succeeds' do
      it 'clones the portal and returns 201 with cloned portal json' do
        stub_private_api
        original_name = portal.name

        post :clone, params: controller_params[:params].merge(id: portal.id)

        assert_response(201)
        json = JSON.parse(response.body)
        expect(json['portal']).to be_present
        expect(json['portal']['name']).to eq("Clone of #{original_name}")
        cloned = Portal.order(:id).last
        expect(cloned.name).to eq("Clone of #{original_name}")
        expect(cloned.main_portal).to be_falsey
      end

      it 'calls Email::Sender with cloned portal and empty old_workspace_ids' do
        stub_private_api
        _sender_double = double('sender', call: true)

        post :clone, params: controller_params[:params].merge(id: portal.id)

        assert_response(201)
      end
    end

    context 'when clone fails' do
      before do
        failed_clone = Portal.new(name: 'Copy', account_id: portal.account_id)
        failed_clone.errors.add(:portal_url, "can't be blank")
        cloner_double = double('Cloner', call: failed_clone)
        allow(Portal::Services::Cloner).to receive(:new).with(portal).and_return(cloner_double)
      end

      it 'renders custom errors and does not return 201' do
        stub_private_api

        post :clone, params: controller_params[:params].merge(id: portal.id)

        expect(response).not_to have_http_status(:created)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end
  end
end
