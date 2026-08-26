# frozen_string_literal: true
RSpec.describe Account, type: :model do
  include TicketHelper

  subject(:validation) { described_class.new }
  before { @agent.make_current }
  it {
    expect(validation).to define_enum_for(:mode)
                            .with_values(itsm: 1, msp: 2)
  }

  describe '# account modes' do
    it 'runs on itsm account by default' do
      expect(@account).to be_itsm
    end

    it 'runs on msp account when metadata is present', account_mode: :msp do
      expect(@account).to be_msp
    end
  end

  describe '#single_entity_mode?' do
    context 'when single_entity_mode is not present' do
      it 'returns true' do
        expect(@account.single_entity_mode?).to be_truthy
      end
    end

    context 'when single_entity_mode is present' do
      context 'when single_entity_mode is true' do
        before do
          @account.account_additional_settings.additional_settings[:single_entity_mode] = true
          @account.save
          @account.clear_account_additional_settings_from_cache
        end

        it 'returns true' do
          expect(@account.single_entity_mode?).to be_truthy
        end
      end

      context 'when single_entity_mode is false' do
        before do
          @account.account_additional_settings.additional_settings[:single_entity_mode] = false
          @account.save
          @account.clear_account_additional_settings_from_cache
        end

        it 'returns false' do
          expect(@account.single_entity_mode?).to be_falsey
        end
      end
    end
  end

  describe '#multi_entity_mode?' do
    context 'when single_entity_mode is not present' do
      it 'returns false' do
        expect(@account.multi_entity_mode?).to be_falsey
      end
    end

    context 'when single_entity_mode is present' do
      context 'when single_entity_mode is true' do
        before do
          @account.account_additional_settings.additional_settings[:single_entity_mode] = true
          @account.save
          @account.clear_account_additional_settings_from_cache
        end

        it 'returns false' do
          expect(@account.multi_entity_mode?).to be_falsey
        end
      end

      context 'when single_entity_mode is false' do
        before do
          @account.account_additional_settings.additional_settings[:single_entity_mode] = false
          @account.save
          @account.clear_account_additional_settings_from_cache
        end

        it 'returns true' do
          expect(@account.multi_entity_mode?).to be_truthy
        end
      end
    end
  end

  describe '#multiple_portals_feature_enabled?' do
    it 'returns true when ESM multi-portal ITSM applies and the multiple_portals_itsm feature is included' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true); allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)
      expect(@account.multiple_portals_feature_enabled?).to be true
    end
    it 'returns false when esm_multiple_portals_itsm? is false' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false); allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)
      expect(@account.multiple_portals_feature_enabled?).to be false
    end
    it 'returns false when the multiple_portals_itsm feature is not included' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true); allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(false)
      expect(@account.multiple_portals_feature_enabled?).to be false
    end
  end
  describe '#disable_msp' do
    before do
      allow(@account).to receive(:remove_feature).with(:msp_plugin); allow(@account).to receive(:disable_integrations); allow(@account).to receive(:delete_email_configs); allow(@account).to receive(:freshid_phase3_enabled?).and_return(true)
    end
    context 'when multiple_portals_feature_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true) }
      it 'calls AccountMode::MspToEsm#call to retain multi-portal and does not delete portals' do
        msp_to_esm = instance_double(AccountMode::MspToEsm)
        expect(AccountMode::MspToEsm).to receive(:new).with(@account).and_return(msp_to_esm); expect(msp_to_esm).to receive(:call); expect(@account).not_to receive(:delete_portals)
        @account.disable_msp
      end
    end
    context 'when multiple_portals_feature_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false) }
      it 'deletes secondary portals and does not run MspToEsm migration' do
        expect(AccountMode::MspToEsm).not_to receive(:new); expect(@account).to receive(:delete_portals)
        @account.disable_msp
      end
    end
  end

  describe '#marketplace_sku' do
    before do
      allow(MarketplaceConfig).to receive_messages(TENANT_NAME: 'freshservice')
    end

    context 'when account is ITSM mode' do
      context 'when D42 flag is enabled' do
        before do
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'returns SKU with _d42 suffix' do
          expect(@account.marketplace_sku).to eq('freshservice_itsm_d42')
        end
      end

      context 'when D42 flag is enabled and cloud type is ESM' do
        before do
          allow(@account).to receive_messages(itam_powered_from_device42?: true, cloud_type: :esm)
        end

        it 'returns SKU without _d42 suffix' do
          expect(@account.marketplace_sku).to eq('freshservice_esm')
        end
      end

      context 'when D42 flag is disabled' do
        before do
          allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'returns normal SKU without suffix' do
          expect(@account.marketplace_sku).to eq('freshservice_itsm')
        end
      end
    end

    context 'when account is MSP mode', account_mode: :msp do
      context 'when D42 flag is enabled' do
        before do
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'returns normal SKU without suffix (D42 suffix only for ITSM)' do
          expect(@account.marketplace_sku).to eq('freshservice_msp')
        end
      end

      context 'when D42 flag is disabled' do
        before do
          allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'returns normal SKU without suffix' do
          expect(@account.marketplace_sku).to eq('freshservice_msp')
        end
      end
    end
  end

  describe '#can_populate_instance_configuration?' do
    before_all do
      @cloned_instance = InstanceManagement::ClonedInstance.new(id: 1, cloned_account_id: @account.id)
    end

    before do
      allow(@account).to receive(:current_instance).and_return(@cloned_instance)
      allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :where, :present?).and_return(true)
    end

    context 'truth scenarios' do
      it 'should return true when all conditions are passed' do
        allow(@account).to receive(:instance_management?).and_return(true)
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@cloned_instance).to receive(:created?).and_return(true)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when current instance is not completed but other active instance is present' do
        allow(@account).to receive(:instance_management?).and_return(true)
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([@cloned_instance])
        # allow(@account.cloned_instances.other_active_instances).to receive(:present?).and_return(true)
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when current instance is not present but other active instance is present' do
        allow(@account).to receive(:instance_management?).and_return(true)
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@account).to receive(:current_instance).and_return(nil)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([@cloned_instance])
        # allow(@account.cloned_instances.other_active_instances).to receive(:present?).and_return(true)
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when current account is cloned account' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(true)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when current account has ws config migration' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(true)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when account has im_detached_clone flag enabled' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:im_detached_clone?).and_return(true)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when current_instance has detached_clone flag enabled' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@cloned_instance).to receive(:detached_clone?).and_return(true)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:im_detached_clone?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return true when both im_detached_clone and current_instance detached_clone are enabled' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@cloned_instance).to receive(:detached_clone?).and_return(true)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:im_detached_clone?).and_return(true)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_truthy
      end

      it 'should return false when both im_detached_clone is not enabled and current_instance is not present' do
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@account).to receive(:current_instance).and_return(nil)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@cloned_instance).to receive(:detached_clone?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:im_detached_clone?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_falsey
      end
    end

    context 'false scenarios' do
      it 'should return false when all conditions are failed' do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :where, :present?).and_return(false)
        allow(@account).to receive(:instance_management?).and_return(false)
        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(@cloned_instance).to receive(:created?).and_return(false)
        allow(@cloned_instance).to receive(:detached_clone?).and_return(false)
        allow(@account.cloned_instances).to receive(:other_active_instances).and_return([])
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:im_detached_clone?).and_return(false)
        allow(@account).to receive(:ws_configs_migration?).and_return(false)

        expect(@account.can_populate_instance_configuration?('IntegrationConfiguration')).to be_falsey
      end
    end
  end

  describe '#urgency_impact_present?' do
    let(:default_starting_account) { 1 }
    let(:redis_key) { ::Itil::RedisKeys::URGENCY_IMPACT_KEY % { account_id: @account.id } }

    before do
      allow(AppConfig).to receive(:[]).with('priority_matrix_default_starting_account').and_return(default_starting_account)
    end

    context 'when account is not a cloned account' do
      before do
        allow(@account).to receive(:cloned_account?).and_return(false)
      end

      it 'uses account id for threshold check and returns true when id is greater than default starting account' do
        allow(@account).to receive(:id).and_return(100)

        expect(@account.urgency_impact_present?).to be true
      end

      it 'checks redis key with account id when id is not greater than default starting account' do
        allow(@account).to receive(:id).and_return(1)
        allow(@account).to receive(:exists?).with(redis_key).and_return(true)

        expect(@account.urgency_impact_present?).to be true
      end

      it 'returns false when id is not greater than default and redis key does not exist' do
        allow(@account).to receive(:id).and_return(1)
        allow(@account).to receive(:exists?).with(redis_key).and_return(false)

        expect(@account.urgency_impact_present?).to be false
      end
    end

    context 'when account is a cloned account' do
      before do
        allow(@account).to receive(:cloned_account?).and_return(true)
      end

      context 'when current_instance and source_account_id are present' do
        let(:source_account_id) { 200 }
        let(:current_instance) { instance_double(InstanceManagement::ClonedInstance, source_account_id: source_account_id) }

        before do
          allow(@account).to receive(:current_instance).and_return(current_instance)
        end

        it 'uses source_account_id for threshold check and returns true when source_account_id is greater than default' do
          expect(@account.urgency_impact_present?).to be true
        end

        it 'falls through to redis check when source_account_id is not greater than default' do
          allow(current_instance).to receive(:source_account_id).and_return(1)
          allow(@account).to receive(:exists?).with(redis_key).and_return(true)

          expect(@account.urgency_impact_present?).to be true
        end

        it 'returns false when source_account_id is not greater than default and redis key does not exist' do
          allow(current_instance).to receive(:source_account_id).and_return(1)
          allow(@account).to receive(:exists?).with(redis_key).and_return(false)

          expect(@account.urgency_impact_present?).to be false
        end
      end

      context 'when source_account_id is nil (current_instance nil or no source)' do
        before do
          allow(@account).to receive(:current_instance).and_return(nil)
        end

        it 'falls through to redis check and returns true when redis key exists' do
          allow(@account).to receive(:exists?).with(redis_key).and_return(true)

          expect(@account.urgency_impact_present?).to be true
        end

        it 'falls through to redis check and returns false when redis key does not exist' do
          allow(@account).to receive(:exists?).with(redis_key).and_return(false)

          expect(@account.urgency_impact_present?).to be false
        end
      end

      context 'when fetch_source_account_id is stubbed (decoupled test of impact logic)' do
        it 'uses fetch_source_account_id for threshold check when cloned' do
          allow(@account).to receive(:fetch_source_account_id).and_return(200)

          expect(@account.urgency_impact_present?).to be true
        end

        it 'falls through to redis when fetch_source_account_id is below threshold' do
          allow(@account).to receive(:fetch_source_account_id).and_return(1)
          allow(@account).to receive(:exists?).with(redis_key).and_return(true)

          expect(@account.urgency_impact_present?).to be true
        end
      end
    end

    context 'boundary: account_id equals default_starting_account' do
      it 'does not return true from threshold and falls through to redis when not cloned' do
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:id).and_return(default_starting_account)
        allow(@account).to receive(:exists?).with(redis_key).and_return(true)

        expect(@account.urgency_impact_present?).to be true
      end

      it 'returns false when account_id equals default and redis key does not exist' do
        allow(@account).to receive(:cloned_account?).and_return(false)
        allow(@account).to receive(:id).and_return(default_starting_account)
        allow(@account).to receive(:exists?).with(redis_key).and_return(false)

        expect(@account.urgency_impact_present?).to be false
      end
    end
  end

  describe '#fetch_source_account_id' do
    it 'returns source_account_id when current_instance is present and has source_account_id' do
      source_account_id = 100
      current_instance = instance_double(InstanceManagement::ClonedInstance, source_account_id: source_account_id)
      allow(@account).to receive(:current_instance).and_return(current_instance)

      expect(@account.fetch_source_account_id).to eq(source_account_id)
    end

    it 'returns nil when current_instance is nil' do
      allow(@account).to receive(:current_instance).and_return(nil)

      expect(@account.fetch_source_account_id).to be_nil
    end

    it 'returns nil when current_instance is present but source_account_id is nil' do
      current_instance = instance_double(InstanceManagement::ClonedInstance, source_account_id: nil)
      allow(@account).to receive(:current_instance).and_return(current_instance)

      expect(@account.fetch_source_account_id).to be_nil
    end
  end

  describe '#enable_portal_designer_for_main_portal' do
    context 'when portal_designer_allowed? returns true' do
      before do
        allow(subject).to receive(:portal_designer_allowed?).and_return(true)
      end

      it 'enables portal_desginer and sets main_portal to enable portal designer on create' do
        expect(subject).to receive(:enable_portal_designer!)
        expect(subject.main_portal).to receive(:enable_portal_designer_on_create!)
        subject.enable_portal_designer_for_main_portal
      end
    end

    context 'when portal_designer_allowed? returns false' do
      before do
        allow(subject).to receive(:portal_designer_allowed?).and_return(false)
      end

      it 'does not enable portal_desginer or set main_portal to enable portal_desginer on create' do
        expect(subject).not_to receive(:enable_portal_designer!)
        expect(subject.main_portal).not_to receive(:enable_portal_designer_on_create!)
        subject.enable_portal_designer_for_main_portal
      end
    end

    context 'When account is a clone account' do
      before do
        Thread.current[:account_clone] = true
      end

      after do
        Thread.current[:account_clone] = nil
      end

      it 'does not enable portal_designer or set main_portal to enable portal_designer on create' do
        expect(subject).not_to receive(:enable_portal_designer!)
        expect(subject.main_portal).not_to receive(:enable_portal_designer_on_create!)
        subject.enable_portal_designer_for_main_portal
      end

      it 'updates erm specific flags with fmp as owner into the portal' do
        allow_any_instance_of(Account).to receive(:update_subscription_im_cloned_account).and_return(true)
        allow_any_instance_of(Account).to receive(:account_additional_settings).and_return(@account.account_additional_settings)
        expect_any_instance_of(FeatureManagement::AccountSyncService).to receive(:call)
        subject.safe_send(:handle_im_cloned_account, true)
      end
    end
  end

  describe '#populate_main_portal_settings' do
    context 'when mee_multiple_portals_erm is enabled - MSP mode' do
      it 'does not update main portal configs' do
        main_portal = instance_double(Portal, configs: {}, save: true)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        allow_any_instance_of(Account).to receive(:main_portal).and_return(main_portal)
        expect(main_portal).to_not receive(:save)

        subject.safe_send(:populate_main_portal_settings)
      end
    end

    context 'when mee_multiple_portals_erm is enabled - ITSM mode' do
      it 'does not update main portal configs' do
        main_portal = instance_double(Portal, configs: {}, save: true)
        allow(main_portal).to receive(:configs=).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:main_portal).and_return(main_portal)
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(double('AdditionalSettings', additional_settings: { change_request_group_ids: 1 }))
        expect(main_portal).to receive(:save).and_return(true)

        subject.safe_send(:populate_main_portal_settings)
      end
    end
  end

  describe '#msteams_upgrade_needed?' do
    context 'when ms teams app is not present' do
      it 'should return false' do
        allow(subject).to receive(:msteams_app).and_return(nil)
        expect(subject.msteams_upgrade_needed?).to be_falsey
      end
    end

    context 'when ms teams app is present' do
      context 'ms teams app version is greater than or equal to the current install version' do
        it 'should return false' do
          allow(subject).to receive(:msteams_app).and_return(msteams_installed_application('V6'))
          expect(subject.msteams_upgrade_needed?).to be_falsey
        end
      end

      context 'msteams app version is less than the current install version' do
        it 'should return true' do
          allow(subject).to receive(:msteams_app).and_return(msteams_installed_application('V3'))
          expect(subject.msteams_upgrade_needed?).to be_truthy
        end
      end
    end

    def msteams_installed_application(version)
      application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
      @ms_config = { inputs: { app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094, version: version } }.with_indifferent_access
      FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
    end
  end

  describe '#gchat_app' do
    it 'returns installed_app_data for service_bot_gchat' do
      gchat_installed = instance_double(Integrations::InstalledApplication)
      expect(@account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_installed)
      expect(@account.gchat_app).to eq(gchat_installed)
    end
  end

  describe '#gchat_conversational_va_exai_enabled?' do
    context 'when both conversational_support_in_gchat_channel? and exai_gchat_integration_exception? are true' do
      before do
        allow(@account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
        allow(@account).to receive(:exai_gchat_integration_exception?).and_return(true)
      end

      it 'returns true' do
        expect(@account.gchat_conversational_va_exai_enabled?).to be true
      end
    end

    context 'when conversational_support_in_gchat_channel? is false' do
      before do
        allow(@account).to receive(:conversational_support_in_gchat_channel?).and_return(false)
        allow(@account).to receive(:exai_gchat_integration_exception?).and_return(true)
      end

      it 'returns false' do
        expect(@account.gchat_conversational_va_exai_enabled?).to be false
      end
    end

    context 'when exai_gchat_integration_exception? is false' do
      before do
        allow(@account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
        allow(@account).to receive(:exai_gchat_integration_exception?).and_return(false)
      end

      it 'returns false' do
        expect(@account.gchat_conversational_va_exai_enabled?).to be false
      end
    end

    context 'when both are false' do
      before do
        allow(@account).to receive(:conversational_support_in_gchat_channel?).and_return(false)
        allow(@account).to receive(:exai_gchat_integration_exception?).and_return(false)
      end

      it 'returns false' do
        expect(@account.gchat_conversational_va_exai_enabled?).to be false
      end
    end
  end

  describe '#writing_assistant_enabled?' do

    before do
      allow(subject).to receive(:addons_from_cache).and_return({})
    end

    it 'returns false when writing_assistant freddy config is disabled' do
      expect(subject.writing_assistant_enabled?).to be_falsey
    end

    context 'when writing_assistant freddy config is enabled' do
      before do
        allow(FreddyConfigs).to receive(:writing_assistant_enabled?).and_return(true)
      end

      context 'when freddy_copilot addon is present' do
        before do
          allow(subject).to receive(:addons_from_cache).and_return({ freddy_copilot: { quantity: 3 } })
        end

        it 'returns true' do
          expect(subject.writing_assistant_enabled?).to be_truthy
        end
      end

      context 'when freddy_copilot addon is not present' do
        context 'when freddy_copilot_exception? is true' do
          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
          end

          it 'returns true' do
            expect(subject.writing_assistant_enabled?).to be_truthy
          end
        end
      end
    end
  end

  context 'workflow service' do
  end

  context 'devops platform' do
    it 'should return true if devops and itil_modules is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
      expect(Account.first.devops_platform_enabled?).to be_truthy
    end

    it 'should return false if devops is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
      expect(Account.first.devops_platform_enabled?).to be_falsey
    end

    it 'should return false if itil_modules is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
      expect(Account.first.devops_platform_enabled?).to be_falsey
    end
  end

  context 'work_schedule' do
    it 'should return true if work_schedule is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:work_schedule).and_return(true)
      expect(Account.first.work_schedule_enabled?).to be_truthy
    end

    it 'should return false if work_schedule is not enabled and workload management is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:work_schedule).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:workload_management_enabled).and_return(true)
      expect(Account.first.work_schedule_enabled?).to be_falsey
    end
  end

  describe '#alert_management_enabled?' do
    let(:workspace) { Workspace.primary_workspace }

    it 'returns false when alert_management feature is not included' do
      allow(@account).to receive(:features_included?).with(:alert_management).and_return(false)
      allow(::Config).to receive(:alert_management).with(workspace).and_return(true)

      expect(@account.alert_management_enabled?).to be_falsey
    end

    it 'returns false when Config.alert_management is false for current workspace' do
      allow(@account).to receive(:features_included?).with(:alert_management).and_return(true)
      allow(::Config).to receive(:alert_management).with(workspace).and_return(false)

      expect(@account.alert_management_enabled?).to be_falsey
    end

    it 'returns true when feature is included and Config.alert_management is truthy' do
      allow(@account).to receive(:features_included?).with(:alert_management).and_return(true)
      allow(::Config).to receive(:alert_management).with(workspace).and_return(true)

      expect(@account.alert_management_enabled?).to be_truthy
    end

    it 'memoizes result per workspace display_id' do
      allow(@account).to receive(:features_included?).with(:alert_management).and_return(true)
      allow(::Config).to receive(:alert_management).with(workspace).and_return(true)

      expect(@account.alert_management_enabled?).to be_truthy
      expect(@account.alert_management_enabled?).to be_truthy
      expect(@account).to have_received(:features_included?).with(:alert_management).once
      expect(::Config).to have_received(:alert_management).with(workspace).once
    end

    context 'when Workspace.current is nil' do
      before do
        allow(Workspace).to receive(:current).and_return(nil)
      end

      it 'uses nil as cache key and returns false when feature not included' do
        allow(@account).to receive(:features_included?).with(:alert_management).and_return(false)

        expect(@account.alert_management_enabled?).to be_falsey
      end
    end
  end

  describe '#deprecated_team_huddle?' do
    it 'should return true if current account_id is greater than account_id in new feature' do
      allow(NewFeature).to receive(:greater_than?).with(:deprecate_team_huddle, @account.id).and_return(true)
      expect(@account.deprecated_team_huddle?).to be_truthy
    end

    it 'should return false if current account_id is less than account_id in new feature' do
      allow(NewFeature).to receive(:greater_than?).with(:deprecate_team_huddle, @account.id).and_return(false)
      expect(@account.deprecated_team_huddle?).to be_falsey
    end

    it 'should return false if new feature has nil' do
      NewFeature.clear(:deprecate_team_huddle)
      expect(@account.deprecated_team_huddle?).to be_falsey
    end
  end

  context 'when plan_name is not in [:enterprise, :pro, :core]' do
    it 'returns Solution::Folder::DEPTH_LOWER_PLAN' do
      allow(account).to receive(:plan_name).and_return(:growth)
      expect(account.folder_hierarchy_limit).to eq(Solution::Folder::DEPTH_LOWER_PLAN)
    end
  end

  context 'when plan_name is in [:enterprise, :pro, :core]' do
    before do
      allow(account).to receive(:plan_name).and_return(:enterprise)
    end

    context 'when folder_hierarchy_limit_in_redis is nil' do
      it 'returns Solution::Folder::DEPTH_HIGHER_PLAN' do
        expect(account.folder_hierarchy_limit).to eq(Solution::Folder::DEPTH_HIGHER_PLAN)
      end
    end

    context 'when folder_hierarchy_limit_in_redis is not nil' do
      context 'when depth is less than Solution::Folder::MAX_HIERARCHY_LIMIT' do
        it 'returns the depth' do
          allow(account).to receive(:folder_hierarchy_limit_in_redis).and_return(3)
          expect(account.folder_hierarchy_limit).to eq(3)
        end
      end

      context 'when depth is greater than MAX_HIERARCHY_LIMIT' do
        it 'returns Solution::Folder::MAX_HIERARCHY_LIMIT' do
          allow(account).to receive(:folder_hierarchy_limit_in_redis).and_return(Solution::Folder::MAX_HIERARCHY_LIMIT + 1)
          expect(account.folder_hierarchy_limit).to eq(Solution::Folder::MAX_HIERARCHY_LIMIT)
        end
      end
    end
  end

  context '#segment' do
    let(:contact_info_response) do
      {
        'email' => 'smb.ae@freshworks.com',
        'demo_scheduling_endpoints' => [
          { event_url: 'https://calendly.com/smb.ae/freshdesk-demo', event_name: 'demo' },
          { event_url: 'https://calendly.com/smb.ae/product-consultation-fd', event_name: 'talk_to_sales' }
        ],
        'source' => source,
        'company_size_range' => company_size_range
      }
    end

    before do
      allow(Rails.env).to receive(:production?).and_return(true)
      allow(subject).to receive(:id).and_return(@account.id)
      allow(subject).to receive(:created_at).and_return(2.hours.ago)
      allow_any_instance_of(Interstellar::Integration).to receive(:fetch_customer_info).and_return(contact_info_response)
    end

    shared_examples 'segment expectation' do |expected_segment|
      it 'returns #{expected_segment}' do
        expect(subject.segment).to eq(AccountConstants::ACCOUNT_SEGMENT_TYPES[expected_segment])
      end
    end
    context 'when company size range is 1000+' do
      let(:source) { '' }
      let(:company_size_range) { '1000+' }
      include_examples 'segment expectation', :non_smb
    end
    context 'when source is Strategic MM TAM' do
      let(:source) { 'Strategic MM TAM' }
      let(:company_size_range) { '' }
      include_examples 'segment expectation', :non_smb
    end
    context 'when source is Field TAM' do
      let(:source) { 'Field TAM' }
      let(:company_size_range) { '51-250' }
      include_examples 'segment expectation', :smb
    end
    context 'when company size range is in valid SMB range' do
      let(:source) { '' }
      let(:company_size_range) { '1-10' }
      include_examples 'segment expectation', :smb
    end
    context 'when source is empty' do
      let(:source) { '' }
      let(:company_size_range) { '51-250' }
      include_examples 'segment expectation', :smb
    end
    context 'when both source and company size are empty' do
      let(:source) { '' }
      let(:company_size_range) { '' }
      include_examples 'segment expectation', :default
    end
  end

  context '#update' do
    it 'should trigger workato tenant name update when account url changed and connector_apps feature present' do
      @account.add_feature(:connector_apps)
      new_domain = "#{Faker::Lorem.word}.#{Faker::Lorem.word}.com"
      @account.full_domain = new_domain
      expect { @account.save }.to change(Workato::AccountUpdater.jobs, :size).by(1)
    end

    it 'should not trigger workato tenant name update when account url changed and connector_apps feature not present' do
      new_domain = "#{Faker::Lorem.word}.#{Faker::Lorem.word}.com"
      @account.full_domain = new_domain
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      expect { @account.save }.to_not change(Workato::AccountUpdater.jobs, :size)
    end
  end

  describe '#aurora_service' do
    it 'enqueues the Aurora::OnboardAuroraService worker' do
      expect(SidekiqWorker).to receive(:enqueue)
                                 .with(Aurora::OnboardAuroraService, {})
      @account.send(:onboard_aurora_service)
    end

    it 'enqueues the Aurora::OffboardAuroraService worker' do
      expect(GlobalSidekiqWorker).to receive(:enqueue)
                                       .with(Aurora::OffboardAuroraService, { account_id: @account.id })
      @account.send(:offboard_aurora_service)
    end
  end

  describe '#update_fs_devops' do
    it 'should update devops platform account if devops_platform_feature is enabled' do
      allow(subject).to receive(:features_included?).and_call_original
      allow(subject).to receive(:features_included?).with(:devops_platform).and_return(true)
      subject.full_domain = Faker::Internet.domain_name
      expect(DevopsPlatform::Public::AccountService).to receive(:update).with({ product_domain: subject.full_domain })
      subject.send :update_fs_devops
    end

    it 'should not update devops platform account if devops_platform_feature is disabled' do
      allow(subject).to receive(:features_included?).and_call_original
      allow(subject).to receive(:features_included?).with(:devops_platform).and_return(false)
      expect(DevopsPlatform::Public::AccountService).not_to receive(:update)
      subject.send :update_fs_devops
    end
  end

  describe '#update_csat_survey_serv' do
    before(:each) do
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
    end

    it 'should update survey serv platform account if csat_survey_serv is enabled' do
      allow(Account.current).to receive(:csat_survey_serv?).and_return(true)
      subject.full_domain = Faker::Internet.domain_name
      subject.send :update_domain_to_survey_serv
      expect(SidekiqWorker).to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not update survey serv platform account if csat_survey_serv is disabled' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
      subject.send :update_domain_to_survey_serv
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end
  end

  context 'workspace incident enabled methods' do
    it 'should return incident enabled workspaces correctly with preloaded data' do
      expect(Account.current.incident_enabled_workspaces).to(
        eq(Workspace.visible.order('display_id').select { |ws| ws.incident_enabled? })
      )
    end

    it 'should return major incident enabled workspaces' do
      expect(Account.current.major_incident_enabled_workspaces).to(
        eq(Workspace.visible.order('display_id').select { |ws| ws.major_incident_enabled? })
      )
    end
  end

  context 'legacy_recaptcha is enabled' do
    it 'should return the proper site and secret key' do
      allow(Account.current).to receive(:legacy_recaptcha?).and_return(true)
      allow(Recaptcha.configuration).to receive(:site_key).and_return('site-key')
      allow(Recaptcha.configuration).to receive(:secret_key).and_return('secret-key')
      expect(Account.current.recaptcha_site_key).to eq('site-key')
      expect(Account.current.recaptcha_secret_key).to eq('secret-key')
    end
  end

  context 'when employee_onboarding_toggle is enabled' do
    it 'returns true' do
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:active).and_return(true)
      allow_any_instance_of(Account).to receive(:employee_onboarding_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:employee_onboarding_form).and_return(EmployeeOnboardingForm.new)
      expect(@account.employee_onboarding_toggle_enabled?).to eq(true)
    end

    it 'returns false' do
      allow_any_instance_of(EmployeeOnboardingForm).to receive(:active).and_return(true)
      allow_any_instance_of(Account).to receive(:employee_onboarding_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:employee_onboarding_form).and_return(EmployeeOnboardingForm.new)
      expect(@account.employee_onboarding_toggle_enabled?).to eq(false)
    end

    it 'returns false' do
      allow_any_instance_of(Account).to receive(:employee_onboarding_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:employee_onboarding_form).and_return(nil)
      expect(@account.employee_onboarding_toggle_enabled?).to eq(nil)
    end
  end

  context 'when journey is configured' do
    it 'returns false' do
      allow(Journeys::ApiHelper).to receive(:fetch_data).and_return({
                                                                      'status' => 200,
                                                                      'message' => 'Journey configs loaded successfully',
                                                                      'response_data' => {
                                                                        'journeyConfigs' => [],
                                                                        'meta_data' => {
                                                                          'current_page': 1,
                                                                          'total_pages': 0,
                                                                          'total_items': 0,
                                                                          'page_size': 30
                                                                        }
                                                                      }
                                                                    })
      expect(@account.journeys_configured?).to eq(false)
    end

    it 'returns true' do
      allow(Journeys::ApiHelper).to receive(:fetch_data).and_return({
                                                                      'status' => 200,
                                                                      'message' => 'Journey configs loaded successfully',
                                                                      'response_data' => {
                                                                        'journeyConfigs' => [{
                                                                                               'id': 6,
                                                                                               'journey_id': 2,
                                                                                               'account_id': 1,
                                                                                               'name': 'journey onboarding',
                                                                                               'description': '',
                                                                                               'status': 'PUBLISHING',
                                                                                               'journey_type_id': 1,
                                                                                               'journey_type_name': 'Onboarding',
                                                                                               'owner_id': 1,
                                                                                               'owner_name': nil,
                                                                                               'owner_profile_pic': nil,
                                                                                               'last_activity_user_id': 1,
                                                                                               'last_activity_user_name': nil,
                                                                                               'last_activity_user_profile_pic': nil,
                                                                                               'initiator_config': {
                                                                                                 'agent_group_type': nil,
                                                                                                 'agent_group_workspaces': nil,
                                                                                                 'agent_groups': nil,
                                                                                                 'requester_group_type': nil,
                                                                                                 'requester_groups': nil,
                                                                                                 'allow_initiator_cancellation': false,
                                                                                                 'stakeholder_id': 21,
                                                                                                 'form': nil
                                                                                               },
                                                                                               'created_at': '2025-08-07T16:52:58-04:00',
                                                                                               'updated_at': '2025-08-11T08:57:17-04:00',
                                                                                               'created_by': 1,
                                                                                               'api_name': 'jn_2_journey_onboarding_1',
                                                                                               'is_latest': false,
                                                                                               'draft_journey_id': nil,
                                                                                               'is_dependent_entity_seeding_complete': true
                                                                                             }],
                                                                        'meta_data' => {
                                                                          'current_page': 1,
                                                                          'total_pages': 0,
                                                                          'total_items': 1,
                                                                          'page_size': 30
                                                                        }
                                                                      }
                                                                    })
      expect(@account.journeys_configured?).to eq(true)
    end

    it 'returns false when response is nil' do
      allow(Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
      expect(@account.journeys_configured?).to eq(false)
    end
  end

  context 'legacy_recaptcha is disabled' do
    before do
      stub_const('RECAPTCHA_CONFIGS', {
        invisible_recaptcha_site_key: 'invisible-site-key',
        invisible_recaptcha_secret_key: 'invisible-secret-key'
      })
    end
    it 'should return the proper site and secret key' do
      allow(Account.current).to receive(:legacy_recaptcha?).and_return(false)
      expect(Account.current.recaptcha_site_key).to eq('invisible-site-key')
      expect(Account.current.recaptcha_secret_key).to eq('invisible-secret-key')
    end
  end

  describe '#eligible_for_nudge?' do
    context 'when freddy copilot addon is present' do
      context 'when copilot nudges redis flag enabled' do
        context 'when mee_stop_copilot_nudges is not enabled' do
          it 'returns true' do
            allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::COPILOT_NUDGES_ENABLED).and_return(true)
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            expect(@account.eligible_for_nudge?).to eq(true)
          end
        end
        context 'when mee_stop_copilot_nudges is enabled' do
          it 'returns false' do
            allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::COPILOT_NUDGES_ENABLED).and_return(true)
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            allow_any_instance_of(Account).to receive(:mee_stop_copilot_nudges?).and_return(true)
            expect(@account.eligible_for_nudge?).to eq(false)
          end
        end
      end
    end
  end

  describe '#portal_url_for_agents' do
    context 'when account is in MSP mode', account_mode: :msp do
      let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }

      before do
        allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
        allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
        allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
      end

      it 'returns MSP client portal URL if portal url is present' do
        msp_client_portal = Client.msp_client_portal
        msp_client_portal.portal_url = "#{Faker::Internet.domain_name}.com"
        msp_client_portal.save!(validate: false)
        expect(@account.portal_url_for_agents).to eq(msp_client_portal.portal_url)
      end

      it 'return account full domain URL if portal url is blank for msp portal' do
        expect(@account.portal_url_for_agents).to eq(@account.full_domain)
      end
    end

    context 'when account is in itsm mode' do
      it 'returns full domain URL of account' do
        expect(@account.portal_url_for_agents).to eq(@account.full_domain)
      end
    end
  end

  describe '#approvals service' do
    before(:each) do
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
    end

    it 'enqueue job to sync approval flag in service side if flag is enabled' do
      allow(Erm).to receive(:enable_for_new_signups?).and_return(true)
      expect(SidekiqWorker).to receive(:enqueue).with(ApprovalsService::ApprovalFlagSyncWorker, anything)
      subject.send :sync_flag_to_approval_service
    end
  end

  describe '#seed_fixtures' do
    context 'when should_seed_inline? is true' do
      before do
        allow(account).to receive(:should_seed_inline?).and_return(true)
      end

      it 'calls Seeds::FixtureHandler.seed_all with :account' do
        expect(Seeds::FixtureHandler).to receive(:seed_all).with(:account)
        account.send(:seed_fixtures)
      end
    end

    context 'when should_seed_inline? is false' do
      before do
        allow(account).to receive(:should_seed_inline?).and_return(false)
      end

      it 'enqueues SeedFixtureWorker with correct parameters' do
        seed_params = { entity: :account, current_account_id: @account.id }
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(SeedFixtureWorker, seed_params)
        account.send(:seed_fixtures)
      end
    end
  end

  describe '#freddy_insights_enabled?' do
    let(:account) { create_test_account }
    before { allow(Account).to receive(:current).and_return(account) }

    it 'returns true when feature is included and freddy config is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow(FreddyConfigs).to receive(:freddy_insights?).and_return(true)
      expect(account.freddy_insights_enabled?).to eq(true)
    end

    it 'returns false when feature is not included' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      allow(FreddyConfigs).to receive(:freddy_insights?).and_return(true)
      expect(account.freddy_insights_enabled?).to eq(false)
    end

    it 'returns false when freddy config is false' do
      allow_any_instance_of(::Account).to receive(:features_included?).and_return(true)
      allow(FreddyConfigs).to receive(:freddy_insights?).and_return(false)
      expect(account.freddy_insights_enabled?).to eq(false)
    end
  end

  describe '#prompts_visibility_enabled?' do
    let(:account) { create_test_account }
    let(:redis_key) { Redis::RedisKeys::PROMPTS_VISIBILITY_ENABLED % { region: 'us-east-1' } }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('us-east-1')
    end

    it 'returns true when Redis key is present' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('enabled')
      expect(account.prompts_visibility_enabled?).to eq(true)
    end

    it 'returns false when Redis key is not present' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
      expect(account.prompts_visibility_enabled?).to eq(false)
    end

    it 'returns false when Redis key is empty' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('')
      expect(account.prompts_visibility_enabled?).to eq(false)
    end
  end

  describe '#modern_text_editor_enabled_previously?' do
    let(:account) { create_test_account }

    before do
      BaseRedis.srem(Redis::RedisKeys::MODERN_TEXT_EDITOR_ENABLED_ACCOUNTS, account.id)
    end

    it 'returns true when the account id is in MODERN_TEXT_EDITOR_ENABLED_ACCOUNTS' do
      BaseRedis.sadd(Redis::RedisKeys::MODERN_TEXT_EDITOR_ENABLED_ACCOUNTS, account.id)
      begin
        expect(account.modern_text_editor_enabled_previously?).to be(true)
      ensure
        BaseRedis.srem(Redis::RedisKeys::MODERN_TEXT_EDITOR_ENABLED_ACCOUNTS, account.id)
      end
    end

    it 'returns false when the account id is not in the set' do
      expect(account.modern_text_editor_enabled_previously?).to be(false)
    end
  end

  describe '#prompts_enabled_account?' do
    let(:account) { create_test_account }
    before { allow(Account).to receive(:current).and_return(account) }

    context 'when prompts_visibility_enabled? returns true' do
      before { allow(account).to receive(:prompts_visibility_enabled?).and_return(true) }

      it 'returns true when freddy_insights_enabled? is true' do
        allow(account).to receive(:freddy_insights_enabled?).and_return(true)
        expect(account.prompts_enabled_account?).to eq(true)
      end

      it 'returns false when freddy_insights_enabled? is false' do
        allow(account).to receive(:freddy_insights_enabled?).and_return(false)
        expect(account.prompts_enabled_account?).to eq(false)
      end
    end

    context 'when prompts_visibility_enabled? returns false' do
      before { allow(account).to receive(:prompts_visibility_enabled?).and_return(false) }

      it 'returns true when copilot_with_insights? is true' do
        allow(account).to receive(:copilot_with_insights?).and_return(true)
        allow(BaseRedis).to receive(:sismember?).and_return(false)
        expect(account.prompts_enabled_account?).to eq(true)
      end

      it 'returns true when account is in PROMPTS_ENABLED_ACCOUNT Redis set' do
        allow(account).to receive(:copilot_with_insights?).and_return(false)
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::PROMPTS_ENABLED_ACCOUNT, account.id).and_return(true)
        expect(account.prompts_enabled_account?).to eq(true)
      end

      it 'returns true when both copilot_with_insights? and Redis set are true' do
        allow(account).to receive(:copilot_with_insights?).and_return(true)
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::PROMPTS_ENABLED_ACCOUNT, account.id).and_return(true)
        expect(account.prompts_enabled_account?).to eq(true)
      end

      it 'returns false when both copilot_with_insights? and Redis set are false' do
        allow(account).to receive(:copilot_with_insights?).and_return(false)
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::PROMPTS_ENABLED_ACCOUNT, account.id).and_return(false)
        expect(account.prompts_enabled_account?).to eq(false)
      end
    end
  end

  describe '#show_kbase_insights?' do
    let(:account) { create_test_account }
    before { allow(Account).to receive(:current).and_return(account) }

    it 'returns true when customer is part of legacy list' do
      allow(account).to receive(:legacy_kb_insights?).and_return(true)
      allow(account).to receive(:freddy_insights_enabled?).and_return(false)
      expect(account.show_kbase_insights?).to eq(true)
    end

    it 'returns true when freddy insights toggled is enabled' do
      allow(account).to receive(:legacy_kb_insights?).and_return(false)
      allow(account).to receive(:freddy_insights_enabled?).and_return(true)
      expect(account.show_kbase_insights?).to eq(true)
    end

    it 'returns false when customer is neighter a part of legacy list not freddy insights enabled' do
      allow(account).to receive(:legacy_kb_insights?).and_return(false)
      allow(account).to receive(:freddy_insights_enabled?).and_return(false)
      expect(account.show_kbase_insights?).to eq(false)
    end
  end

  describe '#can_show_insights?' do
    let(:account) { create_test_account }
    let(:user) { double('User') }
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:freddy_insights_enabled?).and_return(true)
      stub_const('User', Class.new)
      allow(User).to receive(:current).and_return(user)
    end

    it 'returns true if feature flag and user has :ai_freddy_insights workspace' do
      allow(account).to receive(:freddy_copilot_exception?).and_return(false)
      allow(account).to receive(:freddy_insights_feature?).and_return(true)
      allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([1])
      expect(account.can_show_insights?).to eq(true)
    end

    it 'returns false if user is not present' do
      allow(account).to receive(:freddy_insights_feature?).and_return(true)
      allow(User).to receive(:current).and_return(nil)
      expect(account.can_show_insights?).to eq(false)
    end

    it 'returns false if none of the conditions are met' do
      allow(account).to receive(:freddy_insights_feature?).and_return(false)
      allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([])
      expect(account.can_show_insights?).to eq(false)
    end

    it 'returns false even when Freddy Insights config is disabled' do
      # BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % { region: PodConfig['CURRENT_POD'] }, false)
      allow(account).to receive(:freddy_insights_feature?).and_return(true)
      allow(account).to receive(:freddy_insights_enabled?).and_return(false)
      allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([1])
      expect(account.can_show_insights?).to eq(false)
      BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % { region: PodConfig['CURRENT_POD'] }, nil)
    end

    context 'when freddy_insights_popup is enabled' do
      it 'calls show_insights_if_popup_enabled?' do
        BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % { region: PodConfig['CURRENT_POD'] }, true)
        allow(user).to receive(:user_workspaces).with(:freddy_insights).and_return([1])
        expect(account).to receive(:show_insights_if_popup_enabled?)
        expect(account).not_to receive(:show_insights?)
        account.can_show_insights?
        BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % { region: PodConfig['CURRENT_POD'] }, nil)
      end
    end

    context 'when freddy_insights_popup is disabled' do
      it 'calls show_insights?' do
        BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % { region: PodConfig['CURRENT_POD'] }, nil)
        expect(account).not_to receive(:show_insights_if_popup_enabled?)
        expect(account).to receive(:show_insights?)
        account.can_show_insights?
      end
    end

    context 'when er_unified_analytics is enabled' do
      before do
        allow(account).to receive(:er_unified_analytics?).and_return(true)
      end

      it 'returns true when user has view_itil_advanced_reports privilege' do
        allow(account).to receive(:freddy_copilot_exception?).and_return(false)
        allow(account).to receive(:freddy_insights_feature?).and_return(true)
        allow(user).to receive(:user_workspaces).with(:view_itil_advanced_reports).and_return([1])
        allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([1])
        expect(account.can_show_insights?).to eq(true)
      end

      it 'returns false when user lacks view_itil_advanced_reports privilege' do
        allow(account).to receive(:freddy_copilot_exception?).and_return(false)
        allow(account).to receive(:freddy_insights_feature?).and_return(true)
        allow(user).to receive(:user_workspaces).with(:view_itil_advanced_reports).and_return([])
        expect(account.can_show_insights?).to eq(false)
      end
    end
  end

  describe '#show_insights_if_popup_enabled?' do
    let(:account) { create_test_account }
    let(:user) { double('User') }
    let(:subscription) { double(Subscription) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:subscription).and_return(subscription)
      stub_const('User', Class.new)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when enterprise plan/ try higher enterpriseplan is true' do
      context 'when user is account admin' do
        context 'when freddy insights is disabled' do
          context 'when freddy insights workspace is present' do
            it 'returns true' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(false)
              allow(user).to receive(:is_account_admin?).and_return(true)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([:workspace])
              expect(account.show_insights_if_popup_enabled?).to eq(true)
            end
          end

          context 'when freddy insights workspace is not present' do
            it 'returns false' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(false)
              allow(user).to receive(:is_account_admin?).and_return(true)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([])
              expect(account.show_insights_if_popup_enabled?).to eq(false)
            end
          end
        end

        context 'when freddy insights is enabled' do
          context 'when freddy insights workspace is present' do
            it 'returns true' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(true)
              allow(user).to receive(:is_account_admin?).and_return(true)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([:workspace])
              expect(account.show_insights_if_popup_enabled?).to eq(true)
            end
          end

          context 'when freddy insights workspace is not present' do
            it 'returns false' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(true)
              allow(user).to receive(:is_account_admin?).and_return(true)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([])
              expect(account.show_insights_if_popup_enabled?).to eq(false)
            end
          end
        end
      end

      context 'when user is not account admin' do
        context 'when freddy insights is enabled' do
          context 'when freddy insights workspace is present' do
            it 'returns true' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(true)
              allow(user).to receive(:is_account_admin?).and_return(false)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([:workspace])
              expect(account.show_insights_if_popup_enabled?).to eq(true)
            end
          end

          context 'when freddy insights workspace is not present' do
            it 'returns false' do
              allow(subscription).to receive(:enterprise_plan?).and_return(true)
              allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
              allow(account).to receive(:freddy_insights_enabled?).and_return(true)
              allow(user).to receive(:is_account_admin?).and_return(false)
              allow(user).to receive(:user_workspaces).with(:ai_freddy_insights).and_return([])
              expect(account.show_insights_if_popup_enabled?).to eq(false)
            end
          end
        end

        context 'when freddy insights is disabled' do
          it 'returns false when user is not account admin' do
            allow(subscription).to receive(:enterprise_plan?).and_return(true)
            allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
            allow(account).to receive(:freddy_insights_enabled?).and_return(false)
            allow(user).to receive(:is_account_admin?).and_return(false)
            expect(account.show_insights_if_popup_enabled?).to eq(false)
          end
        end
      end

      context 'when try higher enterpriseplan is false' do
        it 'returns false' do
          allow(subscription).to receive(:enterprise_plan?).and_return(false)
          allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
          expect(account.show_insights_if_popup_enabled?).to eq(false)
        end
      end
    end

    context 'when User.current is nil' do
      it 'returns false when freddy insights is enabled' do
        allow(subscription).to receive(:enterprise_plan?).and_return(true)
        allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
        allow(account).to receive(:freddy_insights_enabled?).and_return(true)
        allow(User).to receive(:current).and_return(nil)
        expect(account.show_insights_if_popup_enabled?).to be_falsy
      end

      it 'returns false when freddy insights is disabled' do
        allow(subscription).to receive(:enterprise_plan?).and_return(true)
        allow(account).to receive(:try_higher_plan_enabled?).and_return(false)
        allow(account).to receive(:freddy_insights_enabled?).and_return(false)
        allow(User).to receive(:current).and_return(nil)
        expect(account.show_insights_if_popup_enabled?).to be_falsy
      end
    end
  end

  describe '#workspace_level_app_installation_enabled?' do
    context 'when workspace level app installation redis flag is enabled' do
      it 'returns true regardless of temp feature flag workspace_level_app_installation' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::WORKSPACE_LEVEL_APP_INSTALLATION_FOR_ALL).and_return(true)
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation?).and_return(false)
        expect(@account.workspace_level_app_installation_enabled?).to eq(true)
      end
    end

    context 'when workspace level app installation redis flag is disabled' do
      it 'returns true when temp feature flag is enabled' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::WORKSPACE_LEVEL_APP_INSTALLATION_FOR_ALL).and_return(false)
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation?).and_return(true)
        expect(@account.workspace_level_app_installation_enabled?).to eq(true)
      end

      it 'returns false when temp feature flag is disabled' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::WORKSPACE_LEVEL_APP_INSTALLATION_FOR_ALL).and_return(false)
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation?).and_return(false)
        expect(@account.workspace_level_app_installation_enabled?).to eq(false)
      end
    end
  end

  describe '#fsitim_addon' do
    it 'returns nil if not present addon' do
      expect(@account.fsitim_addon).to eq(nil)
    end

    it 'returns addon if present addon' do
      @account.subscription.addons = [Subscription::Addon.find_by(name: 'Freshservice IT Infra Mgmt Growth')]
      @account.subscription.save(validate: false)
      expect(@account.fsitim_addon[:addon_object].name).to eql('Freshservice IT Infra Mgmt Growth')
    end
  end

  describe '#itim_usage_details' do
    it 'returns nil if d42 api not response' do
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({})
      expect(@account.itim_usage_details).to eq({})
    end

    it 'returns if d42 api response' do
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({itim_packs_required: 1, total_itim_consumed: 100, total_itim_count_including_free_and_paid: 1000, free_itim_provided: 100})
      expect(@account.itim_usage_details).to eq({itim_packs_required: 1, total_itim_consumed: 100, total_itim_count_including_free_and_paid: 1000, free_itim_provided: 100})
    end

    it 'raise exception' do
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error while checking production account for Itim usages, error/).at_least(:once)
      expect(@account.itim_usage_details).to eq({})
    end
  end

  describe '#agents_in_account' do
    let(:agent1) { double('Agent', occasional: false, license_type: 'it', agent_type: 'fs_support') }
    let(:agent2) { double('Agent', occasional: false, license_type: 'it', agent_type: 'default') }
    let(:agent3) { double('Agent', occasional: false, license_type: 'business', agent_type: 'fs_support') }
    let(:agent4) { double('Agent', occasional: false, license_type: 'business', agent_type: 'default') }
    let(:agent5) { double('Agent', occasional: true, license_type: 'it', agent_type: 'fs_support') }
    let(:agent6) { double('Agent', occasional: true, license_type: 'it', agent_type: 'default') }
    let(:agent7) { double('Agent', occasional: true, license_type: 'business', agent_type: 'fs_support') }
    let(:agent8) { double('Agent', occasional: true, license_type: 'business', agent_type: 'default') }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:agents_from_cache).and_return([agent1, agent2, agent3, agent4, agent5, agent6, agent7, agent8])
    end

    it 'returns the count of agents matching the criteria' do
      allow(account).to receive(:er_fw_support_mode?).and_return(true)
      expect(account.agents_in_account('it')).to eq(1) # Only agent2 matches the criteria
    end
  end
  it 'returns the count of agents when er_fw_support_mode? is false' do
    allow(Account.current).to receive(:er_fw_support_mode?).and_return(false)
    allow(account).to receive(:agents_from_cache).and_return([double('Agent', occasional: false, license_type: 'it'), double('Agent', occasional: false, license_type: 'it'), double('Agent', occasional: false, license_type: 'business')])
    expect(account.agents_in_account('it')).to eq(2) # Only one agent matches the criteria
  end
  context 'route_iq' do
    it 'should return true if route_iq is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:route_iq).and_return(true)
      expect(Account.first.route_iq_enabled?).to be_truthy
    end

    it 'should return true if route_iq instance variable is set is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:route_iq).and_return(true)
      account = Account.first
      account.instance_variable_set(:@route_iq, true)
      expect(account.route_iq_enabled?).to be_truthy
    end
  end

  context 'freddy_skillsets_feature_enabled?' do
    it 'returns true when freddy_skillsets feature is enabled' do
      allow(@account).to receive(:features_included?).with(:freddy_skillsets).and_return(true)
      expect(@account.freddy_skillsets_feature_enabled?).to be_truthy
    end

    it 'returns false when freddy_skillsets feature is disabled' do
      allow(@account).to receive(:features_included?).with(:freddy_skillsets).and_return(false)
      expect(@account.freddy_skillsets_feature_enabled?).to be_falsey
    end

    it 'returns cached value when instance variable is already set' do
      allow(@account).to receive(:features_included?).with(:freddy_skillsets).and_return(true)
      @account.instance_variable_set(:@freddy_skillsets, false)
      expect(@account.freddy_skillsets_feature_enabled?).to be_falsey
    end
  end

  context 'freddy_skillsets_enabled?' do
    it 'returns true when both freddy_skillsets? and freddy_skillsets_feature_enabled? are true' do
      allow(@account).to receive(:freddy_skillsets?).and_return(true)
      allow(@account).to receive(:freddy_skillsets_feature_enabled?).and_return(true)
      expect(@account.freddy_skillsets_enabled?).to be_truthy
    end

    it 'returns false when freddy_skillsets? is false' do
      allow(@account).to receive(:freddy_skillsets?).and_return(false)
      allow(@account).to receive(:freddy_skillsets_feature_enabled?).and_return(true)
      expect(@account.freddy_skillsets_enabled?).to be_falsey
    end

    it 'returns false when freddy_skillsets_feature_enabled? is false' do
      allow(@account).to receive(:freddy_skillsets?).and_return(true)
      allow(@account).to receive(:freddy_skillsets_feature_enabled?).and_return(false)
      expect(@account.freddy_skillsets_enabled?).to be_falsey
    end
  end

  describe '#kbase_insights_toggle_eligible?' do
    before { allow(Account).to receive(:current).and_return(@account) }
    context 'when kbase_insights_temp_flag_enabled? is true' do
      context 'when freddy_copilot_addon? is true' do
        it 'returns true' do
          allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
          allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
          expect(@account.kbase_insights_toggle_eligible?).to eq(true)
        end
      end
    end
  end
  describe '#kbase_insights_v2?'  do
    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(false)
      allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(false)
    end

    context 'when no access conditions are met (all false)' do
      it 'returns false' do
        expect(@account.kbase_insights_v2?).to eq(false)
      end
    end

    context 'when freddy_copilot_addon? is true' do
      before { allow(@account).to receive(:freddy_copilot_addon?).and_return(true) }
      it 'returns true' do
        expect(@account.kbase_insights_v2?).to eq(true)
      end
    end

    context 'when kbase_insights_v2_adhoc_accounts? is true' do
      before { allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(true) }
      it 'returns true' do
        expect(@account.kbase_insights_v2?).to eq(true)
      end
    end

    context 'when kbase_insights_access_based_on_freddy_insights? is true' do
      before { allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(true) }
      it 'returns true' do
        expect(@account.kbase_insights_v2?).to eq(true)
      end
    end
    context 'when multiple conditions are true' do
      it 'returns true when all conditions are true' do
        allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(true)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(true)

        expect(@account.kbase_insights_v2?).to be true
      end

      it 'returns true when any two conditions are true' do
        allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(true)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(false)

        expect(@account.kbase_insights_v2?).to be true
      end
    end
  end

  describe '#kbase_insights_v2_adhoc_accounts?' do
    before { allow(Account).to receive(:current).and_return(@account) }
    context 'when account exists in adhoc list' do
      it 'returns true' do
        allow(BaseRedis).to receive(:sismember?).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_ADHOC_ACCOUNTS, @account.id).and_return(true)
        expect(@account.kbase_insights_v2_adhoc_accounts?).to eq(true)
      end
      it 'returns false' do
        allow(BaseRedis).to receive(:sismember?).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_ADHOC_ACCOUNTS, @account.id).and_return(false)
        expect(@account.kbase_insights_v2_adhoc_accounts?).to eq(false)
      end
    end
  end
  describe '#kbase_v2_depricated_account?' do
    before { allow(Account).to receive(:current).and_return(@account) }
    context 'when account exists in depricated list' do
      it 'returns true' do
        allow(BaseRedis).to receive(:sismember?).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_DEPRECATED_ACCOUNTS, @account.id).and_return(true)
        expect(@account.kbase_v2_depricated_account?).to eq(true)
      end
      it 'returns false' do
        allow(BaseRedis).to receive(:sismember?).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_DEPRECATED_ACCOUNTS, @account.id).and_return(false)
        expect(@account.kbase_v2_depricated_account?).to eq(false)
      end
    end
  end
  describe '#kbase_insights_temp_flag_enabled?' do
    before { allow(Account).to receive(:current).and_return(@account) }
    context 'when flag is enabled for account' do
      it 'returns true' do
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_ENABLED % { region: PodConfig['CURRENT_POD'] }).and_return(true)
        expect(@account.kbase_insights_temp_flag_enabled?).to eq(true)
      end
      it 'returns false' do
        allow(BaseRedis).to receive(:sismember?).with(Itil::RedisKeys::KBASE_INSIGHTS_V2_ENABLED % { region: PodConfig['CURRENT_POD'] }).and_return(false)
        expect(@account.kbase_insights_temp_flag_enabled?).to eq(false)
      end
    end
  end
  describe '#kbase_insights_page_visible?' do
    let(:user) { double('User') }
    before do
      allow(Account).to receive(:current).and_return(@account)
      stub_const('User', Class.new)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when temp flag is disabled' do
      before { allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false) }
      it 'returns false regardless of other conditions' do
        allow(@account).to receive(:user_has_kbase_privileges?).and_return(true)
        allow(@account).to receive(:kbase_insights_feature_enabled?).and_return(true)
        expect(@account.kbase_insights_page_visible?).to eq(false)
      end
    end

    context 'when temp flag is enabled' do
      before { allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true) }
      context 'when user lacks privileges' do
        before { allow(@account).to receive(:user_has_kbase_privileges?).and_return(false) }
        it 'returns false regardless of feature enablement' do
          allow(@account).to receive(:kbase_insights_feature_enabled?).and_return(true)
          expect(@account.kbase_insights_page_visible?).to eq(false)
        end
      end
      context 'when user has privileges' do
        before { allow(@account).to receive(:user_has_kbase_privileges?).and_return(true) }
        context 'when features are disabled' do
          before { allow(@account).to receive(:kbase_insights_feature_enabled?).and_return(false) }
          it 'returns false' do
            expect(@account.kbase_insights_page_visible?).to eq(false)
          end
        end
        context 'when features are enabled' do
          before { allow(@account).to receive(:kbase_insights_feature_enabled?).and_return(true) }
          it 'returns true' do
            expect(@account.kbase_insights_page_visible?).to eq(true)
          end
        end
      end
    end
  end

  describe '#user_has_kbase_privileges?' do
    let(:user) { double('User') }

    before do
      stub_const('User', Class.new)
      allow(User).to receive(:current).and_return(user)
    end
    context 'when no current user' do
      before { allow(User).to receive(:current).and_return(nil) }
      it 'returns nil' do
        expect(@account.user_has_kbase_privileges?).to eq(nil)
      end
    end
    context 'when user has publish_solution privilege' do
      before do
        allow(user).to receive(:privilege?).with(:publish_solution).and_return(true)
        allow(user).to receive(:is_admin?).and_return(false)
      end

      it 'returns true' do
        expect(@account.user_has_kbase_privileges?).to eq(true)
      end
    end

    context 'when user does not has publish_solution privilege' do
      before { allow(user).to receive(:privilege?).with(:publish_solution).and_return(false) }
      context 'when user is admin' do
        before { allow(user).to receive(:is_admin?).and_return(true) }
        it 'returns true' do
          expect(@account.user_has_kbase_privileges?).to eq(true)
        end
      end
      context 'when user is not admin' do
        before { allow(user).to receive(:is_admin?).and_return(false) }
        it 'returns false' do
          expect(@account.user_has_kbase_privileges?).to eq(false)
        end
      end
    end
  end
  describe '#kbase_insights_feature_enabled?' do
    context 'when kbase_insights_toggle_on? is enabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_on?).and_return(true)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(false)
        allow(@account).to receive(:legacy_kb_insights?).and_return(false)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(false)
      end

      it 'returns true' do
        expect(@account.kbase_insights_feature_enabled?).to eq(true)
      end
    end

    context 'when kbase_insights_access_based_on_freddy_insights? is enabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_on?).and_return(false)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(true)
        allow(@account).to receive(:legacy_kb_insights?).and_return(false)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(false)
      end

      it 'returns true' do
        expect(@account.kbase_insights_feature_enabled?).to eq(true)
      end
    end

    context 'when legacy_kb_insights? is enabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_on?).and_return(false)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(false)
        allow(@account).to receive(:legacy_kb_insights?).and_return(true)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(false)
      end

      it 'returns true' do
        expect(@account.kbase_insights_feature_enabled?).to eq(true)
      end
    end

    context 'when kbase_insights_v2_adhoc_accounts? is enabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_on?).and_return(false)
        allow(@account).to receive(:kbase_insights_access_based_on_freddy_insights?).and_return(false)
        allow(@account).to receive(:legacy_kb_insights?).and_return(false)
        allow(@account).to receive(:kbase_insights_v2_adhoc_accounts?).and_return(true)
      end

      it 'returns true' do
        expect(@account.kbase_insights_feature_enabled?).to eq(true)
      end
    end
  end
  describe '#kbase_insights_toggle_on?' do
    context 'when account is eligible and toggle is enabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_eligible?).and_return(true)
        allow(FreddyConfigs).to receive(:kbase_insights?).and_return(true)
      end

      it 'returns true' do
        expect(@account.kbase_insights_toggle_on?).to eq(true)
      end
    end

    context 'when account is eligible but toggle is disabled' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_eligible?).and_return(true)
        allow(FreddyConfigs).to receive(:kbase_insights?).and_return(false)
      end

      it 'returns false' do
        expect(@account.kbase_insights_toggle_on?).to eq(false)
      end
    end

    context 'when account is not eligible' do
      before do
        allow(@account).to receive(:kbase_insights_toggle_eligible?).and_return(false)
        allow(FreddyConfigs).to receive(:kbase_insights?).and_return(true)
      end

      it 'returns false' do
        expect(@account.kbase_insights_toggle_on?).to eq(false)
      end
    end
  end
  describe '#kbase_insights_access_based_on_freddy_insights?' do
    context 'when non_copilot_customers_with_freddy_insights_on? is true and account is not deprecated' do
      before do
        allow(@account).to receive(:non_copilot_customers_with_freddy_insights_on?).and_return(true)
        allow(@account).to receive(:kbase_v2_depricated_account?).and_return(false)
      end

      it 'returns true' do
        expect(@account.kbase_insights_access_based_on_freddy_insights?).to eq(true)
      end
    end

    context 'when non_copilot_customers_with_freddy_insights_on? is true but account is deprecated' do
      before do
        allow(@account).to receive(:non_copilot_customers_with_freddy_insights_on?).and_return(true)
        allow(@account).to receive(:kbase_v2_depricated_account?).and_return(true)
      end

      it 'returns false' do
        expect(@account.kbase_insights_access_based_on_freddy_insights?).to eq(false)
      end
    end
  end

  describe '#show_freddy_copilot_notifications?' do
    context 'when total licenses is zero' do
      it 'returns false' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(0)
        expect(@account.show_freddy_copilot_notifications?).to be false
      end
    end

    context 'when available licenses are above absolute threshold' do
      it 'returns true when available licenses > 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(51)
        expect(@account.show_freddy_copilot_notifications?).to be true
      end
    end

    context 'when available licenses are above percentage threshold' do
      it 'returns true when available licenses > 30% of total' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(40) # 40% of 100
        expect(@account.show_freddy_copilot_notifications?).to be true
      end

      it 'returns true when available licenses <= 30% of total but > 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(25) # 25% of 100, but > 20, so returns true
        # Note: 25 > 20, so this will return true due to absolute threshold
        expect(@account.show_freddy_copilot_notifications?).to be true
      end

      it 'returns false when available licenses <= 30% of total and <= 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(15) # 15% of 100, and <= 20
        expect(@account.show_freddy_copilot_notifications?).to be false
      end

      it 'returns true when available licenses > 30% of total and exactly 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(50)
        allow(@account).to receive(:available_co_pilot_count).and_return(20) # 40% of 50, exactly 20
        # Note: 20 is not > 20, but 40% > 30%, so returns true due to percentage threshold
        expect(@account.show_freddy_copilot_notifications?).to be true
      end
    end

    context 'when both thresholds are not met' do
      it 'returns false' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(15) # 15% of 100, and < 20
        expect(@account.show_freddy_copilot_notifications?).to be false
      end
    end

    context 'when available licenses exactly equals threshold' do
      it 'returns true when available licenses = 20 and > 30% of total' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(50)
        allow(@account).to receive(:available_co_pilot_count).and_return(20) # exactly 20, not > 20, but 40% > 30%
        # Note: 20 is not > 20, but 40% > 30%, so returns true due to percentage threshold
        expect(@account.show_freddy_copilot_notifications?).to be true
      end

      it 'returns false when available licenses = 20 and <= 30% of total' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(20) # exactly 20, not > 20, and 20% <= 30%
        expect(@account.show_freddy_copilot_notifications?).to be false
      end

      it 'returns true when available licenses = 30% of total but > 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(100)
        allow(@account).to receive(:available_co_pilot_count).and_return(30) # exactly 30%, not > 30%, but 30 > 20
        # Note: 30 > 20, so this will return true due to absolute threshold
        expect(@account.show_freddy_copilot_notifications?).to be true
      end

      it 'returns false when available licenses = 30% of total and <= 20' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(50)
        allow(@account).to receive(:available_co_pilot_count).and_return(15) # exactly 30% of 50, and <= 20
        # Note: 15 <= 20 and 30% is not > 30%, so returns false
        expect(@account.show_freddy_copilot_notifications?).to be false
      end
    end

    context 'edge cases' do
      it 'handles small license counts correctly' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(10)
        allow(@account).to receive(:available_co_pilot_count).and_return(5) # 50% of 10, but < 20
        expect(@account.show_freddy_copilot_notifications?).to be true
      end

      it 'handles large license counts correctly' do
        allow(@account).to receive(:co_pilot_lic_count).and_return(1000)
        allow(@account).to receive(:available_co_pilot_count).and_return(50) # 5% of 1000, but > 20
        expect(@account.show_freddy_copilot_notifications?).to be true
      end
    end
  end

  describe '#non_copilot_customers_with_freddy_insights_on?' do
    context 'when all conditions are met' do
      before do
        allow(@account).to receive(:kbase_insights_onboard_enabled?).and_return(true)
        allow(@account).to receive(:freddy_copilot_addon?).and_return(false)
        allow(@account).to receive(:freddy_insights_enabled?).and_return(true)
      end

      it 'returns true' do
        expect(@account.non_copilot_customers_with_freddy_insights_on?).to eq(true)
      end
    end

    context 'when account has copilot addon' do
      before do
        allow(@account).to receive(:kbase_insights_onboard_enabled?).and_return(true)
        allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
        allow(@account).to receive(:freddy_insights_enabled?).and_return(true)
      end

      it 'returns false' do
        expect(@account.non_copilot_customers_with_freddy_insights_on?).to eq(false)
      end
    end
  end

  describe '#handle_domain_change' do
    it 'calls IntelligentAssignment::Public::AccountService.execute when route_iq_enabled? is true and domain changes' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:route_iq_enabled?).and_return(true)
      allow(@account).to receive(:previous_changes).and_return({ 'full_domain' => ['old.example.com', 'new.example.com'] })
      allow(SidekiqWorker).to receive(:enqueue)

      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'update', payload: { domain_name: 'new.example.com' })
      @account.send(:handle_domain_change)
    end

    it 'does not call service when route_iq_enabled? is false' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:route_iq_enabled?).and_return(false)
      allow(@account).to receive(:previous_changes).and_return({ 'full_domain' => ['old.example.com', 'new.example.com'] })
      allow(SidekiqWorker).to receive(:enqueue)

      expect(IntelligentAssignment::Public::AccountService).not_to receive(:execute)
      @account.send(:handle_domain_change)
    end

    it 'does not call service when domain does not change' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:route_iq_enabled?).and_return(true)
      allow(@account).to receive(:previous_changes).and_return({ 'full_domain' => ['same.example.com', 'same.example.com'] })

      expect(IntelligentAssignment::Public::AccountService).not_to receive(:execute)
      @account.send(:handle_domain_change)
    end

    it 'logs error and re-raises exception when AccountService.execute fails' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:route_iq_enabled?).and_return(true)
      allow(@account).to receive(:previous_changes).and_return({'full_domain' => ['old.example.com', 'new.example.com']})
      allow(SidekiqWorker).to receive(:enqueue)

      error = StandardError.new('Route-IQ update failed')
      allow(IntelligentAssignment::Public::AccountService).to receive(:execute).and_raise(error)

      expect(IntelligentAssignment::Logger).to receive(:log_error).with(
        exception: error,
        description: 'Route-IQ data sync failed update account',
        current_account_id: @account.id
      )

      expect { @account.send(:handle_domain_change) }.to raise_error(StandardError, 'Route-IQ update failed')
    end
  end

  describe '#email_approval_enabled?' do
    context 'with PostIncidentReport' do
      let(:workspace) { Workspace.current }

      let(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      end

      let(:post_incident_report) do
        FactoryBot.create(:post_incident_report,
                          ticket_id: ticket.id,
                          updated_by: @agent.id,
                          workspace_id: ticket.workspace_id,
                          subject: 'Test PIR Subject'
        )
      end

      context 'when PIR approval notification exists with email_approval option' do
        before do
          workspace.email_notifications.find_or_create_by(
            notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL
          ) do |notification|
            notification.requester_notification = false
            notification.agent_notification = true
            notification.agent_subject_template = 'PIR Approval Required'
            notification.agent_template = 'Please approve this PIR'
            notification.options = { 'email_approval' => true }
          end
        end

        it 'returns true for PostIncidentReport' do
          expect(@account.email_approval_enabled?(post_incident_report)).to be_truthy
        end
      end

      context 'when PIR approval notification exists without email_approval option' do
        before do
          # Update or create notification without email_approval option
          notification = workspace.email_notifications.find_or_create_by(
            notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL
          ) do |notif|
            notif.requester_notification = false
            notif.agent_notification = true
            notif.agent_subject_template = 'PIR Approval Required'
            notif.agent_template = 'Please approve this PIR'
            notif.options = {}
          end
          # Ensure options is empty (in case notification was already created by fixture)
          notification.update!(options: {})
        end

        it 'returns false for PostIncidentReport' do
          expect(@account.email_approval_enabled?(post_incident_report)).to be_falsey
        end
      end

      context 'when PIR approval notification does not exist' do
        before do
          # Ensure no PIR approval notification exists
          workspace.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL).destroy_all
        end

        it 'returns nil for PostIncidentReport' do
          expect(@account.email_approval_enabled?(post_incident_report)).to be_nil
        end
      end
    end
  end

  describe '#enterprise_or_try_higher_plan?' do
    let(:current_account) { @account }
    let(:subscription) { double('Subscription') }
    let(:trial_subscription) { double('TrialSubscription') }

    before do
      allow(Account).to receive(:current).and_return(current_account)
      allow(current_account).to receive(:subscription).and_return(subscription)
      allow(current_account).to receive(:trial_subscriptions).and_return(double('TrialSubscriptions', last: trial_subscription))
    end

    it 'returns true when current subscription is enterprise plan' do
      allow(subscription).to receive(:enterprise_plan?).and_return(true)
      expect(current_account.enterprise_or_try_higher_plan?).to be true
    end

    it 'returns true when try higher plan enabled and trial plan is enterprise' do
      allow(subscription).to receive(:enterprise_plan?).and_return(false)
      allow(current_account).to receive(:try_higher_plan_enabled?).and_return(true)
      allow(trial_subscription).to receive(:trial_plan).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
      expect(current_account.enterprise_or_try_higher_plan?).to be true
    end

    it 'returns false when conditions are not met' do
      allow(subscription).to receive(:enterprise_plan?).and_return(false)
      allow(current_account).to receive(:try_higher_plan_enabled?).and_return(false)
      expect(current_account.enterprise_or_try_higher_plan?).to be false
    end
  end

  describe '#in_bo_grace_period?' do
    context 'when business_object feature is not included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:business_object).and_return(false)
      end

      it 'returns true when account has score in business object data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.in_bo_grace_period?).to be_truthy
      end

      it 'returns false when account has no score in business object data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(nil)
        expect(@account.in_bo_grace_period?).to be_falsey
      end
    end

    context 'when business_object feature is included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:business_object).and_return(true)
      end

      it 'returns false even when account has score in business object data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.in_bo_grace_period?).to be_falsey
      end

      it 'returns false when account has no score in business object data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(nil)
        expect(@account.in_bo_grace_period?).to be_falsey
      end
    end
  end

  describe '#subflows_enabled?' do
    context 'when subflows feature is included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(true)
      end

      it 'returns true regardless of redis key score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.subflows_enabled?).to be_truthy
      end

      it 'returns true when redis key score is also present' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.subflows_enabled?).to be_truthy
      end
    end

    context 'when subflows feature is not included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(false)
      end

      it 'returns true when account has score in subflows data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.subflows_enabled?).to be_truthy
      end

      it 'returns false when account has no score in subflows data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.subflows_enabled?).to be_falsey
      end

      it 'returns true when account has zero score in subflows data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.subflows_enabled?).to be_truthy
      end
    end
  end

  describe '#subflows_in_grace_period?' do
    context 'when subflows feature is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(true)
      end

      it 'returns false when redis key has score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.subflows_in_grace_period?).to be_falsey
      end

      it 'returns false when redis key has no score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.subflows_in_grace_period?).to be_falsey
      end

      it 'returns false when redis key has zero score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.subflows_in_grace_period?).to be_falsey
      end
    end

    context 'when subflows feature is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(false)
      end

      it 'returns true when redis key has score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.subflows_in_grace_period?).to be_truthy
      end

      it 'returns false when redis key has no score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.subflows_in_grace_period?).to be_falsey
      end

      it 'returns true when redis key has zero score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.subflows_in_grace_period?).to be_truthy
      end
    end
  end

  describe '#subflows_feature?' do
    it 'returns true when subflows feature is included' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(true)
      expect(@account.subflows_feature?).to be_truthy
    end

    it 'returns false when subflows feature is not included' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:subflows).and_return(false)
      expect(@account.subflows_feature?).to be_falsey
    end
  end

  describe '#loop_blocks_feature?' do
    # Happy Scenario: Feature flag check
    it 'returns true when loop_blocks feature is included' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(true)
      expect(@account.loop_blocks_feature?).to be_truthy
    end

    # Edge Case: Feature flag disabled
    it 'returns false when loop_blocks feature is not included' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(false)
      expect(@account.loop_blocks_feature?).to be_falsey
    end
  end

  describe '#loop_blocks_enabled?' do
    before do
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when loop_blocks feature is included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(true)
      end

      # Happy Scenario: Feature enabled
      it 'returns true regardless of redis key score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.loop_blocks_enabled?).to be_truthy
      end

      # Happy Scenario: Feature enabled with Redis score
      it 'returns true when redis key score is also present' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.loop_blocks_enabled?).to be_truthy
      end
    end

    context 'when loop_blocks feature is not included' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(false)
      end

      # Happy Scenario: Grace period with Redis score
      it 'returns true when account has score in loop blocks data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.loop_blocks_enabled?).to be_truthy
      end

      # Edge Case: No feature, no Redis score
      it 'returns false when account has no score in loop blocks data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.loop_blocks_enabled?).to be_falsey
      end

      # Edge Case: Zero score in Redis (should be truthy based on .present? check)
      it 'returns true when account has zero score in loop blocks data drop redis key' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.loop_blocks_enabled?).to be_truthy
      end
    end
  end

  describe '#loop_blocks_in_grace_period?' do
    before do
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when loop_blocks feature is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(true)
      end

      # Edge Case: Feature enabled, no grace period
      it 'returns false when redis key has score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.loop_blocks_in_grace_period?).to be_falsey
      end

      # Edge Case: Feature enabled, no grace period
      it 'returns false when redis key has no score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.loop_blocks_in_grace_period?).to be_falsey
      end

      # Edge Case: Feature enabled, no grace period
      it 'returns false when redis key has zero score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.loop_blocks_in_grace_period?).to be_falsey
      end
    end

    context 'when loop_blocks feature is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:loop_blocks).and_return(false)
      end

      # Happy Scenario: Grace period active
      it 'returns true when redis key has score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(1.0)
        expect(@account.loop_blocks_in_grace_period?).to be_truthy
      end

      # Edge Case: No grace period
      it 'returns false when redis key has no score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(nil)
        expect(@account.loop_blocks_in_grace_period?).to be_falsey
      end

      # Happy Scenario: Grace period with zero score
      it 'returns true when redis key has zero score' do
        allow(BaseRedis).to receive(:zscore).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(0.0)
        expect(@account.loop_blocks_in_grace_period?).to be_truthy
      end
    end
  end

  describe '#current_trial_plan_is_enterprise?' do
    context 'when trial subscriptions exist' do
      let(:enterprise_plan_id) { SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }

      it 'returns true when last trial subscription is enterprise plan' do
        trial_subscription = double('TrialSubscription', trial_plan: enterprise_plan_id)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive_message_chain(:trial_subscriptions, :last).and_return(trial_subscription)
        expect(@account.current_trial_plan_is_enterprise?).to be true
      end

      it 'returns false when last trial subscription is not enterprise plan' do
        trial_subscription = double('TrialSubscription', trial_plan: 'other_plan')
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive_message_chain(:trial_subscriptions, :last).and_return(trial_subscription)
        expect(@account.current_trial_plan_is_enterprise?).to be false
      end
    end

    context 'when no trial subscriptions exist' do
      it 'returns false when trial_subscriptions.last is nil' do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive_message_chain(:trial_subscriptions, :last).and_return(nil)
        expect(@account.current_trial_plan_is_enterprise?).to be false
      end
    end
  end

  describe '#update_redis_with_customer_info' do
    let(:cache_key) { Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % { account_id: @account.id } }

    before do
      BaseRedis.remove_key(cache_key) # Clear cache before each test
    end

    context 'when segment_type is default' do
      let(:segment_type) { AccountConstants::ACCOUNT_SEGMENT_TYPES[:default] }

      context 'when account is created within 1 hour' do
        before do
          allow(@account).to receive(:created_at).and_return(30.minutes.ago)
        end

        it 'sets the cache with 1200 seconds (20 minutes) expiry' do
          expect(BaseRedis).to receive(:set_key_and_expiry).with(
            cache_key,
            segment_type,
            1200
          )

          @account.send(:update_redis_with_customer_info, segment_type)
        end

        it 'stores the default segment type in Redis with expiry' do
          @account.send(:update_redis_with_customer_info, segment_type)

          cached_value = BaseRedis.get_key(cache_key)
          expect(cached_value).to eq(segment_type)
        end
      end

      context 'when account is created more than 1 hour ago' do
        before do
          allow(@account).to receive(:created_at).and_return(90.minutes.ago)
        end

        it 'sets the cache without expiry' do
          expect(BaseRedis).to receive(:set_key).with(
            cache_key,
            segment_type
          )

          @account.send(:update_redis_with_customer_info, segment_type)
        end

        it 'stores the default segment type in Redis without expiry' do
          @account.send(:update_redis_with_customer_info, segment_type)

          cached_value = BaseRedis.get_key(cache_key)
          expect(cached_value).to eq(segment_type)
        end
      end
    end

    context 'when segment_type is SMB' do
      let(:segment_type) { AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb] }

      it 'sets the cache without expiry' do
        expect(BaseRedis).to receive(:set_key).with(
          cache_key,
          segment_type
        )

        @account.send(:update_redis_with_customer_info, segment_type)
      end

      it 'stores the SMB segment type in Redis' do
        @account.send(:update_redis_with_customer_info, segment_type)

        cached_value = BaseRedis.get_key(cache_key)
        expect(cached_value).to eq(segment_type)
      end
    end

    context 'when segment_type is non-SMB' do
      let(:segment_type) { AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb] }

      it 'sets the cache without expiry' do
        expect(BaseRedis).to receive(:set_key).with(
          cache_key,
          segment_type
        )

        @account.send(:update_redis_with_customer_info, segment_type)
      end

      it 'stores the non-SMB segment type in Redis' do
        @account.send(:update_redis_with_customer_info, segment_type)

        cached_value = BaseRedis.get_key(cache_key)
        expect(cached_value).to eq(segment_type)
      end
    end
  end
  context 'skill_based_routing' do
    it 'should return true if agent skill routing is fully configured in account' do
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(true)
      Account.current.configs.new(config_type: Config::TYPES[:skill], config: {
        'enabled': true,
        'eligible': true,
        'is_migration_done': true,
        'is_computation_done': true
      }).save

      account = Account.first
      expect(account.agent_skills_configured?).to be_truthy
    end

    it 'should return false if agent skill routing is not fully configured in account' do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(true)
      Account.current.configs.new(config_type: Config::TYPES[:skill], config: {
        'enabled': false,
        'eligible': true,
        'is_migration_done': true,
        'is_computation_done': true
      }).save

      account = Account.first
      expect(account.agent_skills_configured?).to be_falsey
    end

    it 'should return false if it is migrated account present in redis key' do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(true)
      allow(BaseRedis).to receive(:sismember?).and_return(true)
      Account.current.configs.new(config_type: Config::TYPES[:skill], config: {
        'enabled': true,
        'eligible': true,
        'is_migration_done': true,
        'is_computation_done': true
      }).save

      account = Account.first
      expect(account.agent_skills_configured?).to be_falsey
    end
  end

  context '#freddy_skillsets' do
    it 'should return true when freddy_skillsets feature is enabled' do
      @account.features.freddy_skillsets.create unless @account.features.freddy_skillsets?
      @account.features.reload
      @account.clear_account_features_cache
      expect(@account.features.freddy_skillsets?).to be_truthy
    end

    it 'should return false when freddy_skillsets feature is disabled' do
      @account.features.freddy_skillsets.destroy if @account.features.freddy_skillsets?
      @account.features.reload
      @account.clear_account_features_cache
      expect(@account.features.freddy_skillsets?).to be_falsey
    end
  end

  describe '#check_org_accounts_feature and #itim_enabled_for_all_org_multi_account_msp?' do
    let(:org_domain) { 'test-org.example.com' }

    context 'when organisation is not found for domain' do
      before { allow(Organisation).to receive(:find_by).with(domain: org_domain).and_return(nil) }

      it 'returns false' do
        expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be false
      end
    end

    context 'when organisation exists but org_accounts is blank' do
      let(:organisation) do
        Organisation.create!(name: 'Test Org', org_uid: SecureRandom.hex(10), domain: org_domain)
      end

      before { allow(Organisation).to receive(:find_by).with(domain: org_domain).and_return(organisation) }

      it 'returns false without iterating org_accounts' do
        allow(organisation).to receive(:org_accounts).and_return([])
        expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be false
      end
    end

    context 'when organisation exists with org_accounts' do
      let(:organisation) do
        Organisation.create!(name: 'Test Org', org_uid: SecureRandom.hex(10), domain: org_domain)
      end

      before { OrgAccount.create!(account_id: @account.id, org_id: organisation.id) }

      context 'for org_accounts_has_multi_account_msp_enabled?' do
        context 'when all org_accounts have valid account_id' do
          before do
            allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
            allow(@account).to receive(:multi_account_msp_enabled?).and_return(true)
          end

          it 'finds organisation by domain and evaluates block for each org_account with account_id' do
            expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be true
          end

          it 'invokes the block inside Sharding.select_shard_of for each org_account with account_id' do
            received_ids = []
            result = @account.send(:check_org_accounts_feature, org_domain, :any?) do |account_id|
              received_ids << account_id
              true
            end
            expect(result).to be true
            expect(received_ids).to eq([@account.id])
          end
        end

        context 'when an org_account has blank account_id' do
          let(:org_account_with_id) { OrgAccount.find_by(org_id: organisation.id) }
          let(:org_account_blank_id) { double('OrgAccount', account_id: nil) }

          before do
            allow(organisation).to receive(:org_accounts).and_return([org_account_blank_id, org_account_with_id])
            allow(Organisation).to receive(:find_by).with(domain: org_domain).and_return(organisation)
            allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
            allow(@account).to receive(:multi_account_msp_enabled?).and_return(true)
          end

          it 'skips org_accounts with blank account_id' do
            expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be true
          end
        end

        context 'when all org_accounts have blank account_id' do
          let(:org_account_blank_id) { double('OrgAccount', account_id: nil) }

          before do
            allow(organisation).to receive(:org_accounts).and_return([org_account_blank_id])
            allow(Organisation).to receive(:find_by).with(domain: org_domain).and_return(organisation)
          end

          it 'returns false and does not invoke the block' do
            expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be false
          end
        end

        context 'when block raises StandardError' do
          before do
            allow(Account).to receive(:fetch_by_id).with(@account.id).and_raise(StandardError.new('shard error'))
          end

          it 'logs error and returns false for that iteration' do
            expect(Rails.logger).to receive(:error).with(/Error checking feature for account #{@account.id}/)
            expect(@account.org_accounts_has_multi_account_msp_enabled?(org_domain)).to be false
          end
        end
      end
    end

    context 'for itim_enabled_for_all_org_multi_account_msp?' do
      let(:organisation) do
        Organisation.create!(name: 'Test Org', org_uid: SecureRandom.hex(10), domain: org_domain)
      end

      before do
        OrgAccount.create!(account_id: @account.id, org_id: organisation.id)
        allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
      end

      context 'when itam_powered_from_device42? returns true for all accounts' do
        before { allow(@account).to receive(:itam_powered_from_device42?).and_return(true) }

        it 'returns true' do
          expect(@account.itim_enabled_for_all_org_multi_account_msp?(org_domain)).to be true
        end
      end

      context 'when itam_powered_from_device42? returns false for an account' do
        before { allow(@account).to receive(:itam_powered_from_device42?).and_return(false) }

        it 'returns false' do
          expect(@account.itim_enabled_for_all_org_multi_account_msp?(org_domain)).to be false
        end
      end
    end
  end

  describe '#organisation=' do
    let(:old_org) { Organisation.create!(name: Faker::Name.name, org_uid: SecureRandom.hex(10), domain: 'old-org.example.com') }
    let(:new_org) { Organisation.create!(name: Faker::Name.name, org_uid: SecureRandom.hex(10), domain: 'new-org.example.com') }

    before(:each) do
      OrgAccount.create!(account_id: @account.id, org_id: old_org.id) if @account.organisation.nil?
    end

    it 'enqueues Csat::TenantWorker when csat_survey_serv feature is enabled' do
      org_account = @account.organisation.org_accounts.first
      old_org_id = org_account.org_id
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      @account.organisation = new_org
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Csat::TenantWorker,
        action: :org_transfer,
        org_id: old_org_id
      )
      expect(SidekiqWorker).to have_received(:enqueue).with(
        UpdateCitadel,
        hash_including(
          account_id: @account.id,
          action: :update_account,
          metadata: hash_including('fw-otel-organisation-domain', 'fw-otel-freshid-account-id', 'fw-otel-organisation-id')
        )
      )
    end

    it 'enqueues UpdateCitadel with fw-otel org domain, freshid account id, and organisation id when org domain is present' do
      allow(SidekiqWorker).to receive(:enqueue)
      @account.organisation = new_org
      expect(SidekiqWorker).to have_received(:enqueue).with(
        UpdateCitadel,
        hash_including(
          account_id: @account.id,
          action: :update_account,
          metadata: {
            'fw-otel-organisation-domain' => new_org.domain,
            'fw-otel-freshid-account-id' => @account.freshid_account_id,
            'fw-otel-organisation-id' => new_org.org_uid
          }
        )
      )
    end

    it 'does not enqueue Csat::TenantWorker when csat_survey_serv feature is disabled' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue)
      @account.organisation = new_org
      expect(SidekiqWorker).not_to have_received(:enqueue).with(::Csat::TenantWorker, anything)
      expect(SidekiqWorker).to have_received(:enqueue).with(
        UpdateCitadel,
        hash_including(account_id: @account.id, action: :update_account)
      )
    end
  end

  describe '#sync_default_roles_to_fid' do
    let(:role1) { double('Role') }
    let(:role2) { double('Role') }
    let(:roles_collection) { [role1, role2] }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:roles).and_return(roles_collection)
    end

    it 'calls create_freshid_role on each role' do
      expect(role1).to receive(:create_freshid_role)
      expect(role2).to receive(:create_freshid_role)
      @account.send(:sync_default_roles_to_fid)
    end

    it 'logs error when an exception occurs during sync' do
      error_message = 'FreshID API error'
      allow(role1).to receive(:create_freshid_role).and_raise(StandardError.new(error_message))
      expect(Rails.logger).to receive(:error).with("Error occurred while syncing default roles to FID: Acc ID: #{@account.id}, Msg: #{error_message}")
      @account.send(:sync_default_roles_to_fid)
    end

    it 'does not raise an exception when error occurs' do
      allow(role1).to receive(:create_freshid_role).and_raise(StandardError.new('FreshID API error'))
      expect { @account.send(:sync_default_roles_to_fid) }.not_to raise_error
    end
  end

  describe '#va_controlled_rollout_permitted?' do
    let(:account) { Account.new }

    it 'returns true when va_portal_permitted? and mee_va_controlled_rollout? are true' do
      allow(account).to receive(:va_portal_permitted?).and_return(true)
      allow(account).to receive(:mee_va_controlled_rollout?).and_return(true)

      expect(account.va_controlled_rollout_permitted?).to be true
    end

    it 'returns false when va_portal_permitted? is false' do
      allow(account).to receive(:va_portal_permitted?).and_return(false)
      allow(account).to receive(:mee_va_controlled_rollout?).and_return(true)

      expect(account.va_controlled_rollout_permitted?).to be false
    end

    it 'returns false when va_portal_permitted? is false' do
      allow(account).to receive(:va_portal_permitted?).and_return(true)
      allow(account).to receive(:mee_va_controlled_rollout?).and_return(false)

      expect(account.va_controlled_rollout_permitted?).to be false
    end
  end

  describe '#virtual_agent_portal_enabled?' do
    let(:account) { Account.new }

    before do
      allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?)
    end

    context 'when both va_portal_permitted? and FreddyConfigs.virtual_agent_portal_enabled? are true' do
      it 'returns true' do
        allow(account).to receive(:va_portal_permitted?).and_return(true)
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(true)

        expect(account.virtual_agent_portal_enabled?).to be true
      end
    end

    context 'when va_portal_permitted? is false' do
      it 'returns false regardless of FreddyConfigs setting' do
        allow(account).to receive(:va_portal_permitted?).and_return(false)
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(true)

        expect(account.virtual_agent_portal_enabled?).to be false
      end
    end

    context 'when FreddyConfigs.virtual_agent_portal_enabled? is false' do
      it 'returns false regardless of va_portal_permitted?' do
        allow(account).to receive(:va_portal_permitted?).and_return(true)
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(false)

        expect(account.virtual_agent_portal_enabled?).to be false
      end
    end

    context 'when both are false' do
      it 'returns false' do
        allow(account).to receive(:va_portal_permitted?).and_return(false)
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(false)

        expect(account.virtual_agent_portal_enabled?).to be false
      end
    end
  end

  describe 'AccountBlueprint' do
    describe 'skeleton view' do
      describe 'organisation_id field' do
        let(:org_uid) { SecureRandom.uuid }
        let(:organisation) { double('Organisation', org_uid: org_uid) }

        context 'when esm_agent_checklist feature is enabled' do
          before do
            allow(@account).to receive(:esm_agent_checklist?).and_return(true)
          end

          context 'when organisation exists' do
            before do
              allow(@account).to receive(:organisation).and_return(organisation)
            end

            it 'includes organisation_id in the skeleton view' do
              json = AccountBlueprint.render_as_hash(@account, view: :skeleton)
              expect(json.keys).to include(:organisation_id)
              expect(json[:organisation_id]).to eq(org_uid)
            end

            it 'includes organisation_id in the central_skeleton view' do
              json = AccountBlueprint.render_as_hash(@account, view: :central_skeleton)
              expect(json.keys).to include(:organisation_id)
              expect(json[:organisation_id]).to eq(org_uid)
            end
          end

          context 'when organisation is nil' do
            before do
              allow(@account).to receive(:organisation).and_return(nil)
            end

            it 'includes organisation_id as nil in the skeleton view' do
              json = AccountBlueprint.render_as_hash(@account, view: :skeleton)
              expect(json.keys).to include(:organisation_id)
              expect(json[:organisation_id]).to be_nil
            end
          end
        end

        context 'when esm_agent_checklist feature is disabled' do
          before do
            allow(@account).to receive(:esm_agent_checklist?).and_return(false)
            allow(@account).to receive(:organisation).and_return(organisation)
          end

          it 'still includes organisation_id in the skeleton view' do
            json = AccountBlueprint.render_as_hash(@account, view: :skeleton)
            expect(json.keys).to include(:organisation_id)
            expect(json[:organisation_id]).to eq(org_uid)
          end

          it 'still includes organisation_id in the central_skeleton view' do
            json = AccountBlueprint.render_as_hash(@account, view: :central_skeleton)
            expect(json.keys).to include(:organisation_id)
            expect(json[:organisation_id]).to eq(org_uid)
          end
        end
      end
    end
  end

  describe '#chat_ai_agent_studio_enabled?' do
    before do
      allow(@account).to receive(:msp_account?).and_return(false)
      allow(@account).to receive(:mee_chat_ai_agent_studio?).and_return(true)
    end

    it 'returns true when chat_ai_agent feature and allow_ai_agent_studio are both true' do
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      expect(@account.chat_ai_agent_studio_enabled?).to be true
    end

    it 'returns false when chat_ai_agent feature is not included' do
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end

    it 'returns false when allow_ai_agent_studio is false' do
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end
  end

  describe '#allow_ai_agent_studio?' do
    it 'returns true when AI_AGENT_STUDIO Redis key exists' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      expect(@account.send(:allow_ai_agent_studio?)).to be true
    end

    it 'returns false when AI_AGENT_STUDIO Redis key does not exist' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
      expect(@account.send(:allow_ai_agent_studio?)).to be false
    end
  end

  describe '#ai_agent_studio_fields_modified?' do
    it 'returns false when no relevant fields changed' do
      @account.instance_variable_set(:@all_changes, { 'time_zone' => %w[UTC EST] })
      expect(@account.send(:ai_agent_studio_fields_modified?)).to be false
    end

    Account::AI_AGENT_STUDIO_FIELDS.each do |field|
      it "returns true when #{field} is modified" do
        @account.instance_variable_set(:@all_changes, { field => %w[old_value new_value] })
        expect(@account.send(:ai_agent_studio_fields_modified?)).to be true
      end
    end
  end

  describe '#chat_ai_agent_studio_enabled?' do
    it 'returns true when not MSP, chat_ai_agent feature is included, ai_agent_studio is allowed, and mee_chat_ai_agent_studio? is enabled' do
      allow(@account).to receive(:msp_account?).and_return(false)
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(@account).to receive(:allow_ai_agent_studio?).and_return(true)
      allow(@account).to receive(:mee_chat_ai_agent_studio?).and_return(true)
      expect(@account.chat_ai_agent_studio_enabled?).to be true
    end

    it 'returns false when account is MSP' do
      allow(@account).to receive(:msp_account?).and_return(true)
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(@account).to receive(:allow_ai_agent_studio?).and_return(true)
      allow(@account).to receive(:mee_chat_ai_agent_studio?).and_return(true)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end

    it 'returns false when chat_ai_agent feature is not included' do
      allow(@account).to receive(:msp_account?).and_return(false)
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(false)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end

    it 'returns false when ai_agent_studio is not allowed' do
      allow(@account).to receive(:msp_account?).and_return(false)
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(@account).to receive(:allow_ai_agent_studio?).and_return(false)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end

    it 'returns false when mee_chat_ai_agent_studio is not enabled' do
      allow(@account).to receive(:msp_account?).and_return(false)
      allow(@account).to receive(:features_included?).with(:chat_ai_agent).and_return(true)
      allow(@account).to receive(:allow_ai_agent_studio?).and_return(true)
      allow(@account).to receive(:mee_chat_ai_agent_studio?).and_return(false)
      expect(@account.chat_ai_agent_studio_enabled?).to be false
    end
  end

  describe '#chat_ai_agent_deployed_channels' do
    it 'returns cached deployment flags when agent studio is enabled' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(@account).to receive(:chat_ai_agent_deployed_channels_from_cache).and_return(
        slack: true,
        msteams: false,
        gchat: false,
        support_portal: false
      )

      expect(@account.chat_ai_agent_deployed_channels).to eq(
        slack: true,
        msteams: false,
        gchat: false,
        support_portal: false
      )
    end

    it 'returns all false when agent studio is disabled without hitting cache' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      expect(AiAgentChannelMapping).not_to receive(:active_mapping_exists_for_account_channel?)

      expect(@account.chat_ai_agent_deployed_channels).to eq(
        slack: false,
        msteams: false,
        gchat: false,
        support_portal: false
      )
    end
  end

  describe '#chat_ai_agent_deployed_channels_from_cache' do
    it 'checks active mappings per account-level channel type' do
      AiAgentChannelMapping::ACCOUNT_LEVEL_CHANNELS.each_value do |channel_type|
        expect(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
          .with(@account.id, channel_type).and_return(channel_type == 'SLACK')
      end

      expect(@account.chat_ai_agent_deployed_channels_from_cache).to eq(
        slack: true,
        msteams: false,
        gchat: false,
        support_portal: false
      )
    end
  end

  describe '#onboard_to_ai_agent_studio' do
    it 'enqueues AgentStudioAccountUpdateWorker with account id' do
      expect(SidekiqWorker).to receive(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      @account.onboard_to_ai_agent_studio
    end
  end

  describe '#change_risk_management_enabled?' do
    before { allow(Account).to receive(:current).and_return(@account) }

    it 'should return true if itsm_change_risk_mgmt and itil are enabled' do
      allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(@account).to receive(:itil_enabled?).and_return(true)

      expect(@account.change_risk_management_enabled?).to be_truthy
    end

    it 'should return false if itsm_change_risk_mgmt is not enabled' do
      allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(false)
      allow(@account).to receive(:itil_enabled?).and_return(true)

      expect(@account.change_risk_management_enabled?).to be_falsey
    end

    it 'should return false if itil is not enabled' do
      allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(@account).to receive(:itil_enabled?).and_return(false)

      expect(@account.change_risk_management_enabled?).to be_falsey
    end

    it 'should return cached value on subsequent calls without re-evaluating itsm_change_risk_mgmt? or itil_enabled?' do
      allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(@account).to receive(:itil_enabled?).and_return(true)

      expect(@account.change_risk_management_enabled?).to be_truthy
      expect(@account.change_risk_management_enabled?).to be_truthy
      expect(@account).to have_received(:itsm_change_risk_mgmt?).once
      expect(@account).to have_received(:itil_enabled?).once
    end
  end

  describe '#change_risk_survey_enabled?' do
    before { allow(Account).to receive(:current).and_return(@account) }

    it 'should return true if itsm_change_risk_survey and change_risk_management are enabled' do
      allow(@account).to receive(:itsm_change_risk_survey?).and_return(true)
      allow(@account).to receive(:change_risk_management_enabled?).and_return(true)

      expect(@account.change_risk_survey_enabled?).to be_truthy
    end

    it 'should return false if itsm_change_risk_survey is not enabled' do
      allow(@account).to receive(:itsm_change_risk_survey?).and_return(false)
      allow(@account).to receive(:change_risk_management_enabled?).and_return(true)

      expect(@account.change_risk_survey_enabled?).to be_falsey
    end

    it 'should return false if change_risk_management is not enabled' do
      allow(@account).to receive(:itsm_change_risk_survey?).and_return(true)
      allow(@account).to receive(:change_risk_management_enabled?).and_return(false)

      expect(@account.change_risk_survey_enabled?).to be_falsey
    end

    it 'should return cached value on subsequent calls without re-evaluating itsm_change_risk_survey? or change_risk_management_enabled?' do
      allow(@account).to receive(:itsm_change_risk_survey?).and_return(true)
      allow(@account).to receive(:change_risk_management_enabled?).and_return(true)

      expect(@account.change_risk_survey_enabled?).to be_truthy
      expect(@account.change_risk_survey_enabled?).to be_truthy
      expect(@account).to have_received(:itsm_change_risk_survey?).once
      expect(@account).to have_received(:change_risk_management_enabled?).once
    end
  end

  describe '#offboarding_form' do
    it 'is an alias for employee_offboarding_form' do
      expect(@account.offboarding_form).to eq(@account.employee_offboarding_form)
    end

    context 'when form exists' do
      before do
        @account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if @account.employee_offboarding_form.blank?
        @account.reload
      end

      it 'returns the same value as employee_offboarding_form' do
        expect(@account.offboarding_form).to be_present
        expect(@account.offboarding_form).to eq(@account.employee_offboarding_form)
      end
    end

    context 'when form does not exist' do
      before do
        @account.employee_offboarding_form&.destroy
        @account.reload
      end

      it 'returns the same value as employee_offboarding_form' do
        expect(@account.offboarding_form).to be_nil
        expect(@account.offboarding_form).to eq(@account.employee_offboarding_form)
      end
    end
  end

  describe '.array_proto_legacy_fallback?' do
    let(:redis_key) { Redis::RedisKeys::ARRAY_PROTO_LEGACY_FALLBACK }

    before do
      MemoizeUntil.clear_now_for('min', :array_proto_legacy_fallback)
    end

    after do
      MemoizeUntil.clear_now_for('min', :array_proto_legacy_fallback)
    end

    context 'when Redis key exists' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_return(true)
      end

      it 'returns true' do
        expect(described_class.array_proto_legacy_fallback?).to be_truthy
      end
    end

    context 'when Redis key does not exist' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_return(false)
      end

      it 'returns false' do
        expect(described_class.array_proto_legacy_fallback?).to be_falsey
      end
    end

    context 'when BaseRedis.key_exists? raises' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_raise(StandardError, 'redis down')
      end

      it 'returns true' do
        expect(described_class.array_proto_legacy_fallback?).to be(true)
      end
    end

    context 'with memoization' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_return(true)
      end

      it 'uses MemoizeUntil.min with correct parameters' do
        expect(MemoizeUntil).to receive(:min).with(:array_proto_legacy_fallback).and_call_original
        described_class.array_proto_legacy_fallback?
      end

      it 'calls key_exists? once within the memo window' do
        described_class.array_proto_legacy_fallback?
        described_class.array_proto_legacy_fallback?
        expect(BaseRedis).to have_received(:key_exists?).with(redis_key).once
      end
    end
  end
end
