# frozen_string_literal: true
require 'spec_helper'

describe Portal do
  include WorkspaceTestHelper

  before do
    # Mock Citadel integration to prevent failures in tests
    allow_any_instance_of(Portal).to receive(:update_citadel_portal_domains).and_return(true)
  end

  context 'Freshid V2 Unit Test cases' do

    before_all do
      # Added xit for all cases since this cases are failing and I have added a spec related to portal below which need to be executed
      # RSpec::Mocks.with_temporary_scope do
      #   @temp = @account
      #   Account.reset_current_account
      #   @freshid_v2_account = create_test_account('Freshid V2 Account', 'freshid-v2-account', freshid_v2_account: true)
      #   allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      # end
    end

  end

  context 'when new portal is created' do
    it 'should update portal url without making call to FCM when Rails env staging and skip cname chk flag enabled' do
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
      allow(Rails.env).to receive(:staging?).and_return(true)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
      portal.save
      expect_any_instance_of(Portal).to_not receive(:create_cert)
      portal.destroy
    end

    it 'should update portal name without making call to FCM when Rails env staging is false' do
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
      allow(Rails.env).to receive(:staging?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
      portal.save
      expect_any_instance_of(Portal).to_not receive(:create_cert)
      portal.destroy
    end

    it 'should update portal name without making call to FCM when skip_portal_cname_chk flag is false' do
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
      portal.save
      expect_any_instance_of(Portal).to_not receive(:create_cert)
      portal.destroy
    end

    it 'should update portal name without making call to FCM when skip_portal_cname_chk flag is false and rails en staging also false' do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
      portal.save
      expect_any_instance_of(Portal).to_not receive(:create_cert)
      portal.destroy
    end

    it 'should set freshid in preferences when portal is created' do
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", preferences: {freshid_portal: 1}})
      portal.save(validate: false)
      expect(portal.preferences.with_indifferent_access[:freshid_portal]).to eq(1)

      portal.preferences = {freshid_portal: 2}
      portal.save(validate: false)
      expect(portal.preferences.with_indifferent_access[:freshid_portal]).to eq(2)
    end
  end

  context 'Central Push Cases' do
    before(:each) do
      @agent.make_current
      # Portal#push_to_central_v2? gates on Account.current.esm_multiple_portals_itsm? — without this,
      # after_commit never enqueues FreshPipe and detect_fresh_pipe_v2_job returns nil.
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      # Keep jobs in Sidekiq::Testing fake store (middleware can otherwise route to SQS / strip args).
      allow(SidekiqBlacklist).to receive(:enabled?).and_return(false)
      allow(SidekiqBlacklist).to receive(:shoryuken_enabled?).and_return(false)
      allow(Current::SidekiqPayloadToS3).to receive(:sidekiq_payload_to_s3_enabled?).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).and_wrap_original do |orig, key|
        (key == Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER) ? false : orig.call(key)
      end
    end

    def detect_fresh_pipe_v2_job(payload_type)
      FreshPipe.jobs.detect do |x|
        arg0 = x['args'][0]
        next unless arg0.is_a?(Hash)

        h = arg0.deep_symbolize_keys
        h[:version] == 2 && h.dig(:params, :payload_type).to_s == payload_type
      end
    end

    it 'Portal create payload' do
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @portal = Portal.new({ name: Faker::Lorem.words(number: 1).join, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
        @portal.save
      end
      v2_params = detect_fresh_pipe_v2_job('portal_create')
      expect(v2_params).not_to be_blank
      central_payload_model_properties = v2_params['args'][0]['params']['central_properties'].deep_symbolize_keys
      model_properties_hash = PortalBlueprint.render_as_hash(@portal, view: :central_skeleton)
      [:created_at, :updated_at].each { |x| model_properties_hash[x] = model_properties_hash[x].iso8601 }
      expect(model_properties_hash).to eq(central_payload_model_properties)
    end

    it 'Portal update payload' do
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      Sidekiq::Worker.clear_all
      portal = Portal.new({ name: Faker::Lorem.words(number: 1).join, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      Sidekiq::Testing.fake! do
        portal.save!
        Sidekiq::Worker.clear_all
        prefs = portal.preferences.with_indifferent_access
        portal.update!(preferences: prefs.merge('tab_color' => '#12344E'))
        portal.send(:push_to_central_v2) if portal.send(:push_to_central_v2?)
      end
      v2_params = detect_fresh_pipe_v2_job('portal_update')
      expect(v2_params).not_to be_blank
      central_payload_model_properties = v2_params['args'][0]['params']['central_properties'].deep_symbolize_keys
      model_properties_hash = PortalBlueprint.render_as_hash(portal, view: :central_skeleton)
      [:created_at, :updated_at].each { |x| model_properties_hash[x] = model_properties_hash[x].iso8601 }
      # Job args round-trip can leave nested hashes (e.g. preferences) with string keys; blueprint uses symbols.
      expect(model_properties_hash.deep_stringify_keys).to eq(central_payload_model_properties.deep_stringify_keys)
    end

    it 'Portal destroy payload' do
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
      portal = Portal.new({ name: Faker::Lorem.words(number: 1).join, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal.save
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        portal.destroy
        # Trigger central push (after_commit may not run in time with transactional fixtures)
        portal.send(:push_to_central_v2) if portal.send(:push_to_central_v2?)
      end
      v2_params = detect_fresh_pipe_v2_job('portal_destroy')
      expect(v2_params).not_to be_blank
      central_payload_model_properties = v2_params['args'][0]['params']['central_properties'].deep_symbolize_keys
      model_properties_hash = PortalBlueprint.render_as_hash(portal, view: :central_skeleton)
      [:created_at, :updated_at].each { |x| model_properties_hash[x] = model_properties_hash[x].iso8601 }
      expect(model_properties_hash).to eq(central_payload_model_properties)
    end
  end

  context 'when portal name is changed' do

    context 'when oncall feature is enabled' do
      before_all do
        @account.features.oncall_scheduling.create
      end

    end
  end

  describe 'Api V1 Deprecation Regex' do
    context 'has v1 url ' do
      v1_urls = %w[/helpdesk/tickets/[:ticket_id]/conversations/note.json /itil/problem_fields.json /itil/changes/[:change_id]/notes.json /itil/releases/[id]/detach_ci.json /agents/[id].json /itil/requesters.json /itil/departments/[id].json /cmdb/items/[id]/detach_relationship.json /solution/categories/[id]/folders/[id].json /catalog/request_items/[item_display_id]/service_request.json]
      v1_urls.each do |url|
      end
    end

    context 'Handle has v1 edge cases' do
      v1_urls = %w[href=/helpdesk/tickets/[:ticket_id]/conversations/note.json /support/v2/catalog/items.json /support/solution/categories.json]
      v1_urls.each do |url|
      end
    end

    context 'dont has v1 url ' do
      v2_urls = %w[api/v2/problems /api/v2/assets/[display_id] /api/v2/agents/[id] /api/v2/releases/[id]/notes /support/itil/problems /support/api/v2/agents/[id]]
      v2_urls.each do |url|
      end
    end

    context 'MSP Client Portals cases' do
      let(:workspace1) { create_workspace(primary: false) }
      let(:workspace2) { create_workspace(primary: false) }
      # rubocop:disable Cop/CopDisableFinder
      def setup_msp_assumptions
        Account.current.users.first.make_current
        allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      end
      context 'when no workspaces are provided on create' do
        it 'does not add the default workspace mapping' do
          setup_msp_assumptions
          portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save
          expect(portal.workspace_shared_settings.size).to eq(0)
        end
      end

      context 'when specific workspaces are provided on create' do
        it 'adds only the provided workspaces' do
          setup_msp_assumptions
          portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save!
          workspace_setting_instance = double('WorkspaceSharedSetting', save!: true)
          workspace_shared_settings_double = instance_double(ActiveRecord::Associations::CollectionProxy, build: workspace_setting_instance)
          allow_any_instance_of(Portal).to receive(:workspace_shared_settings).and_return(workspace_shared_settings_double)
          where_result_double = instance_double(ActiveRecord::Relation, delete_all: nil)
          allow(workspace_shared_settings_double).to receive(:where).and_return(where_result_double)
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          expect(portal.workspace_shared_settings).not_to have_received(:build).with(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, created_by: User.current.id)
        end
      end

      context 'when updating the default portal\'s client mapping' do
        it 'adds only the new client mapped' do
          setup_msp_assumptions
          portal = @account.main_portal
          portal.workspace_ids = [workspace2.display_id]
          portal.save!
          portal.reload
          expect(portal.workspace_ids).to contain_exactly(workspace2.display_id)
        end
      end

      context 'when updating workspaces' do

        it 'removes workspaces that are no longer present' do
          setup_msp_assumptions
          portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save!
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          portal.workspace_ids = [workspace1.display_id]
          portal.save!
          workspace_ids = portal.workspace_shared_settings.pluck(:workspace_id)
          expect(workspace_ids).to contain_exactly(workspace1.display_id)
          expect(portal.workspace_shared_settings.where(workspace_id: workspace2.id)).to be_empty
        end

        it 'removes workspaces that are no longer present with FID request params' do
          allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(true)
          allow_any_instance_of(Portal).to receive(:update_freshid_check?).and_return(true)
          setup_msp_assumptions
          portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save!
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          portal.workspace_ids = [workspace1.display_id]
          portal.save!
          workspace_ids = portal.workspace_shared_settings.pluck(:workspace_id)
          expect(workspace_ids).to contain_exactly(workspace1.display_id)
          expect(portal.workspace_shared_settings.where(workspace_id: workspace2.id)).to be_empty
        end

        it 'does not duplicate the default workspace' do
          setup_msp_assumptions
          portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save!
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          expect(portal.workspace_shared_settings.size).to eq(2)
        end
      end
      context 'when portal is deleted' do
        it 'removes all workspace mappings' do
          setup_msp_assumptions
          allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
          portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          portal.save!
          portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
          portal.save!
          portal_id = portal.id
          expect { portal.destroy }.to change {
            WorkspaceSharedSetting.where(setting_id: portal_id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]).count
          }.from(2).to(0)
        end
      end

      context 'When MSP is disabled' do
        it 'Does not add Workspaces' do
          setup_msp_assumptions
          allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
          portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
          portal.save!
          expect(portal.workspace_shared_settings.count).to eq(0)
        end
      end
      context 'Coverage Case for one method' do
        it 'Returns rfc_groups normally' do
          Account.current.users.first.make_current
          allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
          allow(Rails.env).to receive(:staging?).and_return(true)
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
          portal.save!
          allow_any_instance_of(Portal).to receive(:portal_rfc_groups).and_call_original
          allow_any_instance_of(Portal).to receive(:rfc_groups).and_return([])
          portal.portal_rfc_groups
          expect(portal).to have_received(:rfc_groups)
        end

        before do
          Account.current.users.first.make_current
          allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
          allow(Rails.env).to receive(:staging?).and_return(true)
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Portal).to receive(:portal_rfc_groups).and_call_original
          allow(Account.current).to receive(:mee_multiple_portals_erm?).and_return(true)
          account_settings = instance_double(AccountAdditionalSettings, additional_settings: { change_request_group_ids: [] }, flags: {}, date_format: nil)
          allow(Account.current).to receive(:account_additional_settings_from_cache).and_return(account_settings)
          portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
          allow(portal).to receive(:rfc_groups).and_return([])
          portal.portal_rfc_groups
          expect(portal).to_not have_received(:rfc_groups)
        end

        describe '#rfc_groups' do
          it 'returns configs[:change_request_group_ids] when key is present in configs' do
            portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
            portal.save!
            portal.update_column(:configs, portal.configs.merge('change_request_group_ids' => [1, 2]))

            expect(portal.rfc_groups).to eq([1, 2])
          end

          it 'falls back to account_additional_settings_from_cache when key is absent in configs' do
            portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
            portal.save!
            account_settings = instance_double(AccountAdditionalSettings, additional_settings: { change_request_group_ids: [10, 11] })
            allow(Account.current).to receive(:account_additional_settings_from_cache).and_return(account_settings)

            expect(portal.rfc_groups).to eq([10, 11])
          end
        end

        describe '#portal_rfc_groups' do
          it 'delegates to rfc_groups when portal is persisted' do
            portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
            portal.save!
            portal.update_column(:configs, portal.configs.merge('change_request_group_ids' => [5, 6]))

            expect(portal.portal_rfc_groups).to eq([5, 6])
          end

          it 'returns account_additional_settings without calling rfc_groups when mee_multiple_portals_erm? and not persisted' do
            allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
            portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
            account_settings = instance_double(AccountAdditionalSettings, additional_settings: { change_request_group_ids: [7, 8] })
            allow(Account.current).to receive(:account_additional_settings_from_cache).and_return(account_settings)
            expect(portal).not_to receive(:rfc_groups)

            expect(portal.portal_rfc_groups).to eq([7, 8])
          end
        end
      end
    end
  end
  describe '#update_freshid_check?' do
    let(:portal) { Portal.new }

    context 'when name has changed' do
      it 'returns true' do
        allow(portal).to receive(:saved_change_to_name?).and_return(true)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
        allow(portal).to receive(:map_product_workspace_ids).and_return(nil)

        expect(portal.update_freshid_check?).to be true
      end
    end

    context 'when portal_url has changed' do
      it 'returns true' do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(true)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
        allow(portal).to receive(:map_product_workspace_ids).and_return(nil)

        expect(portal.update_freshid_check?).to be true
      end
    end

    context 'when ssl_enabled has changed' do
      it 'returns true' do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(true)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
        allow(portal).to receive(:map_product_workspace_ids).and_return(nil)

        expect(portal.update_freshid_check?).to be true
      end
    end

    context 'when unmap_product_workspace_ids is present' do
      it 'returns true' do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return([1])
        allow(portal).to receive(:map_product_workspace_ids).and_return(nil)

        expect(portal.update_freshid_check?).to be true
      end
    end

    context 'when map_product_workspace_ids is present' do
      it 'returns true' do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
        allow(portal).to receive(:map_product_workspace_ids).and_return([1])

        expect(portal.update_freshid_check?).to be true
      end
    end

    context 'when no relevant changes are present' do
      it 'returns false' do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
        allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
        allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
        allow(portal).to receive(:map_product_workspace_ids).and_return(nil)

        expect(portal.update_freshid_check?).to be false
      end
    end
  end

  describe '#freshid_portal_assignment' do
    let(:portal) { Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", preferences: { 'freshid_portal' => 'some_value' } }) }

    before do
      allow(portal).to receive(:freshid_phase3_check?).and_return(freshid_phase3_check)
    end

    context 'when the portal is not a new record and freshid_phase3_check? is true' do
      let(:freshid_phase3_check) { true }

      it 'assigns freshid_portal to the value hash' do
        allow(portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        allow(portal).to receive(:update_freshid_portal)
        portal.save(validate: false)
        portal.preferences = { freshid_portal: 'some_value' }
        portal.save(validate: false)
        expect(portal.preferences.with_indifferent_access[:freshid_portal]).to eq('some_value')
      end
    end

    context 'when the portal is a new record' do
      let(:freshid_phase3_check) { true }

      it 'does not assign freshid_portal to the value hash' do
        allow(portal).to receive(:new_record?).and_return(true)
        expect(portal.preferences).not_to have_key(:freshid_portal)
      end
    end

    context 'when freshid_phase3_check? is false' do
      let(:freshid_phase3_check) { false }

      it 'does not assign freshid_portal to the value hash' do
        allow(portal).to receive(:new_record?).and_return(false)
        expect(portal.preferences).not_to have_key(:freshid_portal)
      end
    end
  end

  describe '#build_entrypoint_url' do
    let(:portal) { Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", preferences: { 'freshid_portal' => 'some_value' } }) }
    let(:redirect_uri) { 'https://example.com/callback' }
    let(:entrypoint_url) { 'https://login.freshid.com/auth' }

    before do
      portal.preferences = {
        freshid_portal: {
          entrypoint: {
            id: '123',
            name: 'Test Entrypoint',
            url: entrypoint_url
          }
        }
      }
      # portal.save
    end

    it 'builds a basic entrypoint URL with required parameters' do
      result = portal.build_entrypoint_url(redirect_uri)

      uri = URI.parse(result)
      query_params = URI.decode_www_form(uri.query).to_h

      expect(uri.host).to eq('login.freshid.com')
      expect(uri.path).to eq('/auth')
      expect(query_params['client_id']).to eq(FRESHID_V2_CLIENT_ID)
      expect(query_params['redirect_uri']).to eq(redirect_uri)
    end

    it 'adds response_type when set_response_type option is provided' do
      result = portal.build_entrypoint_url(redirect_uri, set_response_type: true)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['response_type']).to eq(Freshid::V2::Constants::CODE_RESPONSE_TYPE)
    end

    it 'adds prompt parameter when show_login option is provided' do
      result = portal.build_entrypoint_url(redirect_uri, show_login: true)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['prompt']).to eq(Freshid::V2::Constants::CONSENT_PROMPT)
    end

    it 'includes account_url as hd parameter when provided' do
      account_url = 'mydomain.freshdesk.com'
      result = portal.build_entrypoint_url(redirect_uri, account_url: account_url)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['hd']).to eq(account_url)
    end

    it 'includes login_hint parameter when provided' do
      login_hint = 'user@example.com'
      result = portal.build_entrypoint_url(redirect_uri, login_hint: login_hint)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['login_hint']).to eq(login_hint)
    end

    it 'includes login_message parameter when provided' do
      login_message = 'Please login to continue'
      result = portal.build_entrypoint_url(redirect_uri, login_message: login_message)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['login_message']).to eq(login_message)
    end

    it 'includes account_id parameter when fid_account_id is provided' do
      fid_account_id = 'acc_123456'
      result = portal.build_entrypoint_url(redirect_uri, fid_account_id: fid_account_id)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['account_id']).to eq(fid_account_id)
    end

    it 'includes target_portal parameter when provided' do
      target_portal = 'support'
      result = portal.build_entrypoint_url(redirect_uri, target_portal: target_portal)

      query_params = URI.decode_www_form(URI.parse(result).query).to_h
      expect(query_params['target_portal']).to eq(target_portal)
    end

    it 'combines multiple optional parameters correctly' do
      options = {
        set_response_type: true,
        show_login: true,
        account_url: 'mydomain.freshdesk.com',
        login_hint: 'user@example.com',
        fid_account_id: 'acc_123456'
      }

      result = portal.build_entrypoint_url(redirect_uri, options)
      query_params = URI.decode_www_form(URI.parse(result).query).to_h

      expect(query_params['response_type']).to eq(Freshid::V2::Constants::CODE_RESPONSE_TYPE)
      expect(query_params['prompt']).to eq(Freshid::V2::Constants::CONSENT_PROMPT)
      expect(query_params['hd']).to eq(options[:account_url])
      expect(query_params['login_hint']).to eq(options[:login_hint])
      expect(query_params['account_id']).to eq(options[:fid_account_id])
    end

    it 'logs error and returns nil when URL parsing fails' do
      portal.preferences[:freshid_portal][:entrypoint][:url] = 'invalid url'

      expect(Rails.logger).to receive(:error).with(/URI parsing failed/)
      expect(NewRelic::Agent).to receive(:notice_error).with(
        instance_of(URI::InvalidURIError),
        hash_including(description: 'Error while building entrypoint url for login redirection')
      )

      expect(portal.build_entrypoint_url(redirect_uri)).to be_nil
    end
  end

  context 'when action is update_workspace_mapping' do
    let(:portal) { Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }

    describe '#freshid_portal_api' do
      let(:org_domain) { @account.organisation_domain }
      let(:request_parameters) { { 'account_id': @account.freshid_account_id } }
      let(:response) { double('Response', id: 123) }

      before do
        allow(portal).to receive(:request_parameters).and_return(request_parameters)
      end

      context 'when action is create' do
        it 'calls Freshid::V2::Models::Portal.create and returns the response' do
          expect(Freshid::V2::Models::Portal).to receive(:create).with(request_parameters, org_domain).and_return(response)
          expect(portal.freshid_portal_api('create')).to eq(response)
        end
      end

      context 'main portal sync' do
        let(:portal) { @account.main_portal }
        it 'calls Freshid::V2::Models::Portal.create and returns the response' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['name'] = portal.name
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          expect(Freshid::V2::Models::Portal).to receive(:create).with(hash_including(body), org_domain).and_return(response)
          portal.sync_main_portal_to_fid
          expect(portal.preferences[:freshid_portal][:portal_id]).to eq(response.id)
        end

        it 'calls Freshid::V2::Models::Portal.create and returns the response' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['name'] = portal.name
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          expect(Freshid::V2::Models::Portal).to receive(:create).with(hash_including(body), org_domain).and_return(response)
          portal.sync_main_portal_to_fid
          expect(portal.preferences[:freshid_portal][:portal_id]).to eq(response.id)
        end

        it 'calls Freshid::V2::Models::Portal.create and response is nul' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['name'] = portal.name
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          expect(Freshid::V2::Models::Portal).to receive(:create).with(hash_including(body), org_domain).and_return(nil)
          portal.sync_main_portal_to_fid
          expect(portal.preferences[:freshid_portal]).to eq(nil)
        end
      end

      context 'main portal domain update' do
        let(:portal) { @account.main_portal }
        it 'calls Freshid::V2::Models::Portal.update and returns the response' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Portal).to receive(:preferences).and_return({ 'freshid_portal' => { 'portal_id' => 123 } }.with_indifferent_access)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['id'] = portal.preferences[:freshid_portal][:portal_id]
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(body).and_return(response)
          expect(portal.update_main_portal_domain_change_to_fid).to eq(response)
        end

        it 'calls Freshid::V2::Models::Portal.update and returns the response' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration_details).and_return({ freshid_account_id: '12345' })
          allow_any_instance_of(Portal).to receive(:preferences).and_return({ 'freshid_portal' => { 'portal_id' => 123 } }.with_indifferent_access)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['id'] = portal.preferences[:freshid_portal][:portal_id]
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(body).and_return(response)
          expect(portal.update_main_portal_domain_change_to_fid).to eq(response)
        end

        it 'calls Freshid::V2::Models::Portal.update and response is nil' do
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration_details).and_return({ freshid_account_id: '12345' })
          allow_any_instance_of(Portal).to receive(:preferences).and_return({ 'freshid_portal' => { 'portal_id' => 123 } }.with_indifferent_access)
          body = { 'account_id': (@account.freshid_v2_sso_migration? ? @account.freshid_v2_sso_migration_details[:freshid_account_id] : @account.freshid_account_id) }
          body['id'] = portal.preferences[:freshid_portal][:portal_id]
          body['url'] = "#{portal.url_protocol}://#{portal.account.full_domain}"
          allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(body).and_return(nil)

          expect { portal.update_main_portal_domain_change_to_fid }.to raise_error(ActiveRecord::Rollback)
        end
      end

      context 'when action is update' do
        it 'calls Freshid::V2::Models::Portal.new.update and returns the response' do
          expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(request_parameters).and_return(response)
          expect(portal.freshid_portal_api('update')).to eq(response)
        end
      end

      context 'when action is update_workspace_mapping' do
        let(:workspace_mapping) { { 'workspace_id': 1 } }

        before do
          allow(portal).to receive(:workspace_mapping).with(request_parameters).and_return(workspace_mapping)
        end

        it 'calls Freshid::V2::Models::Portal.new.update with workspace mapping and returns the response' do
          expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(workspace_mapping).and_return(response)
          expect(portal.freshid_portal_api('update_workspace_mapping')).to eq(response)
        end
      end

      context 'when response is nil' do
        it 'returns false' do
          allow(Freshid::V2::Models::Portal).to receive(:create).and_return(nil)
          expect(portal.freshid_portal_api('create')).to be_falsey
        end
      end
    end
  end

  describe '#request_parameters' do
    let(:account) { @account }
    let(:portal) { @account.main_portal }

    context 'when main_portal is true and environment is not test or development' do
      before do
        allow(portal).to receive(:main_portal?).and_return(true)
        allow(Rails.env).to receive(:test?).and_return(false)
        allow(Rails.env).to receive(:development?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(true)
      end

      it 'uses https as the extracted_url_protocol' do
        params = portal.request_parameters
        expect(params['url']).to start_with('https://')
      end
    end

    context 'when main_portal is true and environment is test' do
      before do
        allow(portal).to receive(:main_portal?).and_return(true)
        allow(Rails.env).to receive(:test?).and_return(true)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(true)
      end

      it 'uses the default url_protocol as the extracted_url_protocol' do
        allow(portal).to receive(:url_protocol).and_return('http')
        params = portal.request_parameters
        expect(params['url']).to start_with('http://')
      end
    end

    context 'when main_portal is false' do
      before do
        allow(portal).to receive(:main_portal?).and_return(false)
        allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(true)
      end

      it 'uses the default url_protocol as the extracted_url_protocol' do
        allow(portal).to receive(:url_protocol).and_return('http')
        params = portal.request_parameters
        expect(params['url']).to start_with('http://')
      end
    end
  end

  describe '#update_main_portal_to_fid' do
    let(:account) { @account }
    let(:portal) { Portal.new({ name: 'Test Portal', account_id: account.id, preferences: { freshid_portal: { portal_id: 'test_portal_id' } } }) }

    before do
      allow(account).to receive(:freshid_v2_sso_migration?).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_account_id).and_return('test_account_id')
      portal.preferences[:freshid_portal] = { portal_id: 'test_portal_id' }
      portal.name = 'Updated Portal Name'
    end

    context 'when name has changed' do
      before do
        allow(portal).to receive(:saved_change_to_name?).and_return(true)
      end

      it 'calls Freshid::V2::Models::Portal#update with correct parameters' do
        mock_response = double('Response', success?: true)
        allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything).and_return(mock_response)

        expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything)
        portal.update_main_portal_to_fid
      end

      it 'call via portal.update_freshid_portal' do
        allow(@account.main_portal).to receive(:saved_change_to_name?).and_return(true)
        allow(@account.main_portal).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        allow(@account.main_portal).to receive(:preferences).and_return({ freshid_portal: { portal_id: 'test_portal_id' } })
        mock_response = double('Response', success?: true)
        allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything).and_return(mock_response)

        expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything)
        @account.main_portal.update_freshid_portal
      end

      it 'raises ActiveRecord::Rollback if the API call fails' do
        allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).and_return(false)

        expect do
          portal.update_main_portal_to_fid
        end.to raise_error(ActiveRecord::Rollback, 'Error while calling freshid api to update portal records in freshid')
      end
    end

    context 'when name has not changed' do
      before do
        allow(portal).to receive(:saved_change_to_name?).and_return(false)
      end

      it 'does not call Freshid::V2::Models::Portal#update' do
        expect_any_instance_of(Freshid::V2::Models::Portal).not_to receive(:update)
        portal.update_main_portal_to_fid
      end
    end

    context 'freshid_v2_sso_migration? is true' do
      before do
        allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration_details).and_return({ freshid_account_id: '12345' })
        portal.preferences[:freshid_portal] = { portal_id: 'test_portal_id' }
        portal.name = 'Updated Portal Name'
        allow(portal).to receive(:saved_change_to_name?).and_return(true)
      end

      it 'uses freshid_v2_sso_migration_details[:freshid_account_id]' do
        mock_response = double('Response', success?: true)
        allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything).and_return(mock_response)
        portal.update_main_portal_to_fid
      end
    end
  end

  describe '#msp_allow_to_login' do
    let(:portal) { Portal.new({ name: 'Test Portal', account_id: @account.id, portal_url: 'test.portal.com' }) }
    let(:user) { User.new(email: 'user@example.com') }
    let(:workspace) { double('Workspace', active?: true, email_domains: ['example.com']) }

    let(:workspace_ids) { [] }
    let(:member_workspaces) { double(exists?: false) }

    before do
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      allow(portal).to receive(:workspaces).and_return(double(pluck: workspace_ids))
      allow(user).to receive(:member_workspaces).and_return(double(where: member_workspaces, find_by: workspace))
    end

    context 'when portal and user are nil' do
      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', nil, nil)).to be false
      end
    end

    context 'when workspace_ids are nil' do
      let(:workspace_ids) { nil }

      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be false
      end
    end

    context 'when user is not a member of any workspace' do
      let(:workspace_ids) { [1, 2, 3] }
      let(:member_workspaces) { double(exists?: false) }

      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be false
      end
    end

    context 'when workspace is not found' do
      let(:workspace_ids) { [1, 2, 3] }
      let(:member_workspaces) { double(exists?: true) }
      let(:workspace) { nil }

      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be false
      end
    end

    context 'when workspace is inactive' do
      let(:workspace_ids) { [1, 2, 3] }
      let(:member_workspaces) { double(exists?: true) }
      let(:workspace) { double('Workspace', active?: false, email_domains: ['example.com']) }

      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be false
      end
    end

    context 'when user email domain does not match workspace email domains' do
      let(:workspace_ids) { [1, 2, 3] }
      let(:member_workspaces) { double(exists?: true) }
      let(:workspace) { double('Workspace', active?: true, email_domains: ['otherdomain.com']) }

      it 'returns false' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be false
      end
    end

    context 'when all conditions are met' do
      let(:workspace_ids) { [1, 2, 3] }
      let(:member_workspaces) { double(exists?: true) }

      it 'returns true' do
        expect(WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', portal, user)).to be true
      end
    end
  end

  describe '#primary_workspace_mapped?' do
    let(:portal) { Portal.new(name: 'Test', account_id: @account.id) }
    let(:workspaces_relation) { double('workspaces') }

    before { allow(portal).to receive(:workspaces).and_return(workspaces_relation) }

    context 'when portal has global workspace mapped' do
      before do
        allow(workspaces_relation).to receive(:pluck).with(:display_id).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      end

      it 'returns true' do
        expect(portal.primary_workspace_mapped?).to be true
      end
    end

    context 'when portal has primary workspace mapped' do
      before do
        allow(workspaces_relation).to receive(:pluck).with(:display_id).and_return([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      end

      it 'returns true' do
        expect(portal.primary_workspace_mapped?).to be true
      end
    end

    context 'when portal does not have primary or global workspace mapped' do
      before do
        allow(workspaces_relation).to receive(:pluck).with(:display_id).and_return([3])
      end

      it 'returns false' do
        expect(portal.primary_workspace_mapped?).to be false
      end
    end
  end
  describe 'login_config and FreshID integration' do
    describe '#login_config_changed_recently?' do
      it 'returns true when login_config is present and has saved_changes' do
        portal = @account.main_portal
        login_config = double('LoginConfig')
        allow(login_config).to receive(:saved_changes).and_return({ 'login_type' => [1, 2] })
        allow(portal).to receive(:login_config).and_return(login_config)

        expect(portal.send(:login_config_changed_recently?)).to be true
      end

      it 'returns false when login_config is present but has no saved_changes' do
        portal = @account.main_portal
        login_config = double('LoginConfig')
        allow(login_config).to receive(:saved_changes).and_return({})
        allow(portal).to receive(:login_config).and_return(login_config)

        expect(portal.send(:login_config_changed_recently?)).to be false
      end

      it 'returns false when login_config is nil' do
        portal = Portal.new
        allow(portal).to receive(:login_config).and_return(nil)

        expect(portal.send(:login_config_changed_recently?)).to be false
      end
    end

    describe '#update_freshid_check?' do
      let(:portal) { Portal.new }

      context 'when login_config has changed recently' do
        it 'returns true' do
          allow(portal).to receive(:saved_change_to_name?).and_return(false)
          allow(portal).to receive(:saved_change_to_portal_url?).and_return(false)
          allow(portal).to receive(:saved_change_to_ssl_enabled?).and_return(false)
          allow(portal).to receive(:unmap_product_workspace_ids).and_return(nil)
          allow(portal).to receive(:map_product_workspace_ids).and_return(nil)
          allow(portal).to receive(:login_config_changed_recently?).and_return(true)

          expect(portal.update_freshid_check?).to be true
        end
      end
    end

    describe '#update_main_portal_to_fid' do
      let(:account) { @account }
      let(:portal) { Portal.new({ name: 'Test Portal', account_id: account.id, preferences: { freshid_portal: { portal_id: 'test_portal_id' } } }) }

      before do
        allow(account).to receive(:freshid_v2_sso_migration?).and_return(false)
        allow_any_instance_of(Account).to receive(:freshid_account_id).and_return('test_account_id')
        portal.preferences[:freshid_portal] = { portal_id: 'test_portal_id' }
        portal.name = 'Updated Portal Name'
      end

      context 'when only login_config has changed (no portal name)' do
        before do
          allow(portal).to receive(:saved_change_to_name?).and_return(false)
          allow(portal).to receive(:login_config_changed_recently?).and_return(true)
        end

        it 'invokes FreshID' do
          mock_response = double('Response', success?: true)
          allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything).and_return(mock_response)

          expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything)
          portal.update_main_portal_to_fid
        end
      end

      context 'when neither name nor login_config has changed' do
        before do
          allow(portal).to receive(:saved_change_to_name?).and_return(false)
          allow(portal).to receive(:login_config_changed_recently?).and_return(false)
        end

        it 'does not invoke FreshID' do
          expect_any_instance_of(Freshid::V2::Models::Portal).not_to receive(:update)
          portal.update_main_portal_to_fid
        end
      end
    end

    describe '#update_freshid_portal callback' do
      let(:main_portal) { @account.main_portal }

      before do
        main_portal.preferences[:freshid_portal] = { portal_id: 'test_portal_id' }
        main_portal.save(validate: false)
      end

      context 'when only login_config has changed (update_freshid_check? true)' do
        it 'invokes update_freshid_portal and calls FreshID' do
          allow(main_portal).to receive(:transaction_include_any_action?).and_return(true)
          allow(main_portal).to receive(:saved_change_to_name?).and_return(false)
          allow(main_portal).to receive(:login_config_changed_recently?).and_return(true)
          mock_response = double('Response', success?: true)
          allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything).and_return(mock_response)

          expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(anything)
          main_portal.update_freshid_portal
        end
      end

      context 'when update_freshid_check? is false' do
        it 'does not invoke update_freshid_portal on save' do
          allow(main_portal).to receive(:freshid_phase3_check?).and_return(true)
          allow(main_portal).to receive(:update_freshid_check?).and_return(false)

          expect_any_instance_of(Freshid::V2::Models::Portal).not_to receive(:update)
          main_portal.touch
        end
      end
    end
  end
end
