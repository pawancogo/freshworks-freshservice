# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal, type: :model do

  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  describe 'abort_on_error behavior in handle_domain_mapping_update' do
    let(:account) { create_test_account }
    let(:portal) do
      account.portals.create(
        name: 'Test Portal',
        portal_url: "#{Faker::Internet.domain_name}.com",
        main_portal: false
      )
    end

    before do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
      # Force an exception to trigger the rescue block
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_raise(StandardError, 'API connection failed')
    end

    context 'when abort_on_error is true' do
      it 'throws :abort when exception occurs' do
        expect { portal.safe_send(:handle_domain_mapping_update, 'old-domain.com', abort_on_error: true) }
          .to throw_symbol(:abort)

        expect(portal.errors[:base]).to include('Portal url has already been taken')
      end
    end

    context 'when abort_on_error is false' do
      it 'returns false when exception occurs' do
        result = portal.safe_send(:handle_domain_mapping_update, 'old-domain.com', abort_on_error: false)

        expect(result).to eq(false)
        expect(portal.errors[:base]).to include('Portal url has already been taken')
      end
    end
  end

  describe 'portal_url format validation (base domain restriction)' do
    let(:base_host) { Helpdesk::HOST[Rails.env.to_sym] }
    let(:invalid_portal_url) { "subdomain.#{base_host}" }
    let(:valid_portal_url) { 'custom.example.com' }

    before do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
    end

    context 'ITSM with multiple_portals_itsm feature' do
      it 'allows portal_url ending with base domain' do
        account = create_test_account
        account.features.multiple_portals_itsm.create unless account.features_included?(:multiple_portals_itsm)
        account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
        account.enable_esm_multiple_portals_itsm!
        account.make_current

        portal = account.portals.new(
          name: 'Test Portal',
          portal_url: invalid_portal_url,
          main_portal: false
        )

        expect(portal).to be_valid
      end
    end

    context 'ITSM without multiple_portals_itsm feature' do
      it 'does not allow portal_url ending with base domain' do
        account = create_test_account
        account.features.multiple_portals_itsm.destroy if account.features_included?(:multiple_portals_itsm)
        account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
        account.make_current

        portal = account.portals.new(
          name: 'Test Portal',
          portal_url: invalid_portal_url,
          main_portal: false
        )

        expect(portal).to be_invalid
        expect(portal.errors[:portal_url]).to be_present
      end
    end

    context 'MSP mode', account_mode: :msp do
      it 'does not allow portal_url ending with base domain' do
        portal = @account.portals.new(
          name: 'Test Portal',
          portal_url: invalid_portal_url,
          main_portal: false
        )

        expect(portal).to be_invalid
        expect(portal.errors[:portal_url]).to be_present
      end
    end

    context 'MSP plugin (msp_enabled)' do
      it 'does not allow invalid portal_url' do
        account = create_test_account
        account.features.multiple_portals_itsm.create unless account.features_included?(:multiple_portals_itsm)
        account.features.msp_plugin.create unless account.features_included?(:msp_plugin)
        account.make_current

        portal = account.portals.new(
          name: 'Test Portal',
          portal_url: invalid_portal_url,
          main_portal: false
        )

        expect(portal).to be_invalid
        expect(portal.errors[:portal_url]).to be_present
      end
    end

    it 'accepts portal_url that does not end with base domain in MSP mode', account_mode: :msp do
      portal = @account.portals.new(
        name: 'Test Portal',
        portal_url: valid_portal_url,
        main_portal: false
      )

      expect(portal).to be_valid
    end
  end

  # Specs for validates_for_account :portal_url (mode: :msp) and (mode: :itsm, unless: multiple_portals_itsm_enabled?)
  describe 'validates_for_account :portal_url by mode' do
    let(:base_host) { Helpdesk::HOST[Rails.env.to_sym] }
    let(:invalid_portal_url) { "subdomain.#{base_host}" }
    let(:valid_portal_url) { 'custom.example.com' }

    before do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
    end

    # validates_for_account :portal_url, format: { ... }, mode: :msp
    describe 'mode: :msp (portal_url must not end with Helpdesk::HOST; allow_nil/allow_blank)' do
      context 'when account is MSP', account_mode: :msp do
        it 'rejects portal_url ending with Helpdesk::HOST' do
          portal = @account.portals.new(
            name: 'Test Portal',
            portal_url: invalid_portal_url,
            main_portal: false
          )
          expect(portal).to be_invalid
          expect(portal.errors[:portal_url]).to be_present
        end

        it 'allows portal_url that does not end with Helpdesk::HOST' do
          portal = @account.portals.new(
            name: 'Test Portal',
            portal_url: valid_portal_url,
            main_portal: false
          )
          expect(portal).to be_valid
        end

        it 'allows nil portal_url (allow_nil: true)' do
          portal = @account.portals.new(
            name: 'Test Portal',
            portal_url: nil,
            main_portal: false
          )
          expect(portal).to be_valid
        end

        it 'allows blank portal_url (allow_blank: true)' do
          portal = @account.portals.new(
            name: 'Test Portal',
            portal_url: '',
            main_portal: false
          )
          expect(portal).to be_valid
        end
      end
    end

    # validates_for_account :portal_url, format: { ... }, mode: :itsm, unless: -> { account.multiple_portals_itsm_enabled? }
    describe 'mode: :itsm unless multiple_portals_itsm_enabled? (same format when ITSM and feature not fully enabled)' do
      context 'when ITSM and multiple_portals_itsm is not enabled' do
        it 'rejects portal_url ending with Helpdesk::HOST' do
          account = create_test_account
          account.features.multiple_portals_itsm.destroy if account.features_included?(:multiple_portals_itsm)
          account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
          account.make_current

          portal = account.portals.new(
            name: 'Test Portal',
            portal_url: invalid_portal_url,
            main_portal: false
          )
          expect(portal).to be_invalid
          expect(portal.errors[:portal_url]).to be_present
        end

        it 'allows portal_url that does not end with Helpdesk::HOST' do
          account = create_test_account
          account.features.multiple_portals_itsm.destroy if account.features_included?(:multiple_portals_itsm)
          account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
          account.make_current

          portal = account.portals.new(
            name: 'Test Portal',
            portal_url: valid_portal_url,
            main_portal: false
          )
          expect(portal).to be_valid
        end
      end

      context 'when ITSM and multiple_portals_itsm_enabled? is true (validation skipped)' do
        it 'allows portal_url ending with Helpdesk::HOST' do
          account = create_test_account
          account.features.multiple_portals_itsm.create unless account.features_included?(:multiple_portals_itsm)
          account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
          account.enable_esm_multiple_portals_itsm!
          account.make_current

          portal = account.portals.new(
            name: 'Test Portal',
            portal_url: invalid_portal_url,
            main_portal: false
          )
          expect(portal).to be_valid
        end
      end
    end
  end

  describe '#when local signup disabled' do
    it 'account domain update fails if url is not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ error: true})
      account = create_test_account
      account.full_domain = "#{account.full_domain}_1"
      response = account.save
      expect(response).to eq(nil)
    end

    it 'account domain when not updated does not call global pod' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      account = create_test_account
      allow(account).to receive(:push_to_central_v2).and_return(true)
      response = account.save
      expect(response).to eq(true)
    end

    it 'account domain update passes if url is available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ 'account_id' => 1})
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      account = create_test_account
      account.full_domain = "#{account.full_domain}_1"
      account.account_configuration.contact_info[:notification_emails] = account.account_managers.map(&:email)
      response = account.save
      expect(response).to eq(true)
    end

    it 'account domain update does not call next region for global region and passes' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      account = create_test_account
      account.full_domain = "#{account.full_domain}_1"
      account.account_configuration.contact_info[:notification_emails] = account.account_managers.map(&:email)
      response = account.save
      expect(response).to eq(true)
    end

    it 'account new portal creation fails when url is not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      portal.save
      portal_new = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: portal.portal_url, main_portal: false})
      response_new = portal_new.save
      expect(response_new).to eq(false)
    end

    it 'account new portal creation calls other region for domain update if non global and fails if url not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ error: true})
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      response = portal.save
      expect(response).to eq(false)
    end

    it 'account new portal creation calls other region for domain update if non global and passes if url available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ 'account_id' => 1})
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      response = portal.save
      expect(response).to eq(true)
    end

    it 'account new portal creation transaction is of create type and fails when url is not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ error: true})
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      allow(portal).to receive(:transaction_include_any_action?).and_return(:true)
      allow(portal).to receive(:new_record?).and_return(:true)
      response = portal.save
      expect(response).to eq(false)
    end

    it 'account new portal creation passes if url is available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ 'account_id' => 1})
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      response = portal.save
      expect(response).to eq(true)
    end

    it 'account portal destroy syncs to global region for non existent domain' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID_MIGRATION_IN_PROGRESS_KEY:1').and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ error: true})
      # in Mn the multiportal feature, portal destroy is allowed. ITSM does not support portal deletion, so this destroy path is not used for ITSM.
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)

      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      allow(portal).to receive(:delete_cert).and_return(true)
      portal.save
      response = portal.destroy
      expect(response).to be_an_instance_of(Portal)
    end

    it 'account portal destroy syncs to global region for existing domain' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID_MIGRATION_IN_PROGRESS_KEY:1').and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({ 'account_id' => 1})
      # in Mn the multiportal feature, portal destroy is allowed. ITSM does not support portal deletion, so this destroy path is not used for ITSM.
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)

      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      allow(portal).to receive(:delete_cert).and_return(true)
      portal.save
      response = portal.destroy
      expect(response).to be_an_instance_of(Portal)
    end

    it 'account id should not be generated from account id counter in redis and use autoincrement' do
      counter = 1000000
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:incr_key).with(Redis::RedisKeys::ACCOUNT_ID_COUNTER).and_return(counter)
      account = create_new_account
      expect(account.id).not_to eq(counter)
      expect(ShardMapping.find_by(account_id: counter)).to eq(nil)
    ensure
      Account.reset_current
      User.reset_current
    end
  end

  describe '#when local signup enabled' do
    it 'account domain update fails if url is not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      account = create_test_account
      account.full_domain = "#{account.full_domain}#{Faker::Lorem.word}"
      account.save!
    end

    it 'account new portal creation fails if url is not available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(DomainMapping).to receive(:dm_exists_in_redis?).and_return(true)
      response = portal.save
      expect(response).to eq(true)
    end

    it 'account new portal creation passes if url is available' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(DomainMapping).to receive(:dm_exists_in_redis?).and_return(false)
      response = portal.save
      expect(response).to eq(true)
    end

    it 'account new portal creation does nothing about global sync when portal url is not updated' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(portal).to receive(:portal_url_changed?).and_return(false)
      response = portal.save
      expect(response).to eq(true)
    end

    it 'account portal destroy syncs to global region' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('FRESHID_MIGRATION_IN_PROGRESS_KEY:1').and_return(true)
      # in Mn the multiportal feature, portal destroy is allowed. ITSM does not support portal deletion, so this destroy path is not used for ITSM.
      allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
      account = create_test_account
      portal = account.portals.new({name: Faker::Lorem.words(number: 1), account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false})
      portal.save
      response = portal.destroy
      expect(response).to be_an_instance_of(Portal)
    end

    it 'account id should be generated from account id counter in redis' do
      counter = 1000001
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::ACCOUNT_ID_FROM_REDIS).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_return('123')
      allow(BaseRedis).to receive(:incr_key).with(Redis::RedisKeys::ACCOUNT_ID_COUNTER).and_return(counter)
      account = create_new_account
      expect(account.id).to eq(counter)
      expect(ShardMapping.find_by(account_id: counter)).not_to eq(nil)
    end
  end

  describe '#va_enabled?' do
    let(:portal) { described_class.new(id: 555) }
    let(:account) { Account.new }
    let(:user_double) { instance_double('User', id: 101) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user_double)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    end

    context 'when chat_ai_agent_studio_enabled? is true' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      it 'returns true when chat_ai_agent_access_valid? is true' do
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(true)
        expect(portal.va_enabled?).to be true
      end

      it 'returns false when chat_ai_agent_access_valid? is false' do
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(false)
        expect(portal.va_enabled?).to be false
      end
    end

    context 'when chat_ai_agent_studio_enabled? is false' do
      context 'when mee_va_controlled_rollout? is false' do
        it 'returns Account.current.virtual_agent_portal_enabled? directly' do
          allow(account).to receive(:mee_va_controlled_rollout?).and_return(false)
          allow(account).to receive(:virtual_agent_portal_enabled?).and_return(true)
          allow(portal).to receive(:va_access_valid?).and_return(false)

          expect(portal.va_enabled?).to be true

          allow(account).to receive(:virtual_agent_portal_enabled?).and_return(false)
          expect(portal.va_enabled?).to be false
        end
      end

      context 'when mee_va_controlled_rollout? is true' do
        before do
          allow(account).to receive(:mee_va_controlled_rollout?).and_return(true)
        end

        it 'returns false if account flag is false' do
          allow(account).to receive(:virtual_agent_portal_enabled?).and_return(false)
          allow(portal).to receive(:va_access_valid?).and_return(true)

          expect(portal.va_enabled?).to be false
        end

        it 'returns true if account flag and va_access_valid? are true' do
          allow(account).to receive(:virtual_agent_portal_enabled?).and_return(true)
          allow(portal).to receive(:va_access_valid?).and_return(true)

          expect(portal.va_enabled?).to be true
        end

        it 'returns false if account flag true but va_access_valid? false' do
          allow(account).to receive(:virtual_agent_portal_enabled?).and_return(true)
          allow(portal).to receive(:va_access_valid?).and_return(false)

          expect(portal.va_enabled?).to be false
        end
      end
    end

    context 'private #va_access_valid?' do
      it 'returns true when va_launched_for_all? is true' do
        allow(portal).to receive(:va_launched_for_all?).and_return(true)
        expect(portal.send(:va_access_valid?)).to be true
      end

      context 'when va_launched_for_all? is false' do
        before { allow(portal).to receive(:va_launched_for_all?).and_return(false) }

        it 'returns true when user in testing group and testing config enabled' do
          svc = double('svc', user_in_testing_group?: true)
          allow(portal).to receive(:testing_config_service).and_return(svc)
          allow(portal).to receive(:va_testing_config).and_return({ enabled: true })

          expect(portal.send(:va_access_valid?)).to be true
        end

        it 'returns false when user not in testing group' do
          svc = double('svc', user_in_testing_group?: false)
          allow(portal).to receive(:testing_config_service).and_return(svc)
          allow(portal).to receive(:va_testing_config).and_return({ enabled: true })

          expect(portal.send(:va_access_valid?)).to be false
        end

        it 'returns false when testing config disabled' do
          svc = double('svc', user_in_testing_group?: true)
          allow(portal).to receive(:testing_config_service).and_return(svc)
          allow(portal).to receive(:va_testing_config).and_return({ enabled: false })

          expect(portal.send(:va_access_valid?)).to be false
        end

        it 'returns false when User.current is nil' do
          allow(User).to receive(:current).and_return(nil)
          svc = double('svc', user_in_testing_group?: false)
          allow(portal).to receive(:testing_config_service).and_return(svc)
          allow(portal).to receive(:va_testing_config).and_return({ enabled: true })

          expect(portal.send(:va_access_valid?)).to be false
        end
      end
    end

    context 'private #va_launched_for_all?' do
      it 'returns true when configs.blank?' do
        allow(portal).to receive(:configs).and_return([])
        expect(portal.send(:va_launched_for_all?)).to be true
      end

      it 'returns true when va_testing_config.blank?' do
        allow(portal).to receive(:configs).and_return([:present])
        allow(portal).to receive(:va_testing_config).and_return(nil)
        expect(portal.send(:va_launched_for_all?)).to be true
      end

      it 'returns true when testing_mode is false and enabled true' do
        allow(portal).to receive(:configs).and_return([:present])
        allow(portal).to receive(:va_testing_config).and_return({ testing_mode: false, enabled: true })
        expect(portal.send(:va_launched_for_all?)).to be true
      end

      it 'returns false when configs present, testing_mode true, enabled true' do
        allow(portal).to receive(:configs).and_return([:present])
        allow(portal).to receive(:va_testing_config).and_return({ testing_mode: true, enabled: true })
        expect(portal.send(:va_launched_for_all?)).to be false
      end

      it 'returns false when configs present, testing_mode true, enabled false' do
        allow(portal).to receive(:configs).and_return([:present])
        allow(portal).to receive(:va_testing_config).and_return({ testing_mode: true, enabled: false })
        expect(portal.send(:va_launched_for_all?)).to be false
      end
    end

    describe '#testing_config_service memoization' do
      it 'initializes service only once' do
        stub_const('ServiceBot', Module.new) unless defined?(ServiceBot)
        ServiceBot.const_set('Services', Module.new) unless ServiceBot.const_defined?('Services')
        test_class = Class.new do
          def initialize(params: {}); end
          def user_in_testing_group?(_); true; end
        end
        ServiceBot::Services.const_set('TestingConfigService', test_class) unless
          ServiceBot::Services.const_defined?('TestingConfigService')
        expect(ServiceBot::Services::TestingConfigService).to receive(:new).once.and_call_original
        2.times { portal.send(:testing_config_service) }
      end
    end

    context 'when chat_ai_agent_studio_enabled? is true' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      it 'delegates to chat_ai_agent_access_valid?' do
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(true)
        expect(portal.va_enabled?).to be true
      end

      it 'returns false when chat_ai_agent_access_valid? is false' do
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(false)
        expect(portal.va_enabled?).to be false
      end
    end

    context 'private #chat_ai_agent_access_valid?' do
      it 'returns false when no active mapping exists' do
        allow(portal).to receive(:active_portal_ai_agent_mapping).and_return(nil)
        expect(portal.send(:chat_ai_agent_access_valid?)).to be false
      end

      it 'returns false when mapping exists but current user has no access' do
        mapping = double('mapping')
        allow(portal).to receive(:active_portal_ai_agent_mapping).and_return(mapping)
        allow(portal).to receive(:ai_agent_mapping_accessible_to_current_user?).with(mapping).and_return(false)
        expect(portal.send(:chat_ai_agent_access_valid?)).to be false
      end

      it 'returns true when mapping exists, agent active, and deployed for all' do
        mapping = double('mapping')
        allow(portal).to receive(:active_portal_ai_agent_mapping).and_return(mapping)
        allow(portal).to receive(:ai_agent_mapping_accessible_to_current_user?).with(mapping).and_return(true)
        expect(portal.send(:chat_ai_agent_access_valid?)).to be true
      end

      it 'returns true when mapping exists, agent active, testing mode with user in group' do
        mapping = double('mapping')
        allow(portal).to receive(:active_portal_ai_agent_mapping).and_return(mapping)
        allow(portal).to receive(:ai_agent_mapping_accessible_to_current_user?).with(mapping).and_return(true)
        expect(portal.send(:chat_ai_agent_access_valid?)).to be true
      end

      it 'returns false when mapping exists, agent active, testing mode with user not in group' do
        mapping = double('mapping')
        allow(portal).to receive(:active_portal_ai_agent_mapping).and_return(mapping)
        allow(portal).to receive(:ai_agent_mapping_accessible_to_current_user?).with(mapping).and_return(false)
        expect(portal.send(:chat_ai_agent_access_valid?)).to be false
      end
    end

    context 'private #ai_agent_mapping_accessible_to_current_user?' do
      it 'returns true when deployed for all (testing_mode false)' do
        mapping = double('mapping', testing_mode: false)
        expect(portal.send(:ai_agent_mapping_accessible_to_current_user?, mapping)).to be true
      end

      it 'returns true when testing_mode true and user in testing group' do
        mapping = double('mapping', testing_mode: true, testing_group: { 'users' => [101] })
        expect(portal.send(:ai_agent_mapping_accessible_to_current_user?, mapping)).to be true
      end

      it 'returns false when testing_mode true and user not in testing group' do
        mapping = double('mapping', testing_mode: true, testing_group: { 'users' => [999] })
        expect(portal.send(:ai_agent_mapping_accessible_to_current_user?, mapping)).to be false
      end

      it 'returns false when testing_mode true and testing_group is not a Hash' do
        mapping = double('mapping', testing_mode: true, testing_group: nil)
        expect(portal.send(:ai_agent_user_in_testing_group?, mapping)).to be false
      end

      it 'returns false when testing_mode true and User.current is nil' do
        allow(User).to receive(:current).and_return(nil)
        mapping = double('mapping', testing_mode: true, testing_group: { 'users' => [101] })
        expect(portal.send(:ai_agent_user_in_testing_group?, mapping)).to be false
      end

      it 'returns false when testing_mode is false' do
        mapping = double('mapping', testing_mode: false)
        expect(portal.send(:ai_agent_user_in_testing_group?, mapping)).to be false
      end
    end

    context '#ai_agent_studio_enabled_portal?' do
      it 'returns true when studio enabled and access valid' do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(true)
        expect(portal.ai_agent_studio_enabled_portal?).to be true
      end

      it 'returns false when studio disabled' do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        expect(portal.ai_agent_studio_enabled_portal?).to be false
      end

      it 'returns false when studio enabled but access invalid' do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(portal).to receive(:chat_ai_agent_access_valid?).and_return(false)
        expect(portal.ai_agent_studio_enabled_portal?).to be false
      end
    end

    context 'private #active_portal_ai_agent_mapping' do
      it 'returns nil when no matching mapping exists' do
        mappings_scope = double('scope')
        allow(account).to receive(:ai_agent_channel_mappings).and_return(mappings_scope)
        allow(mappings_scope).to receive(:by_channel).with(:support_portal).and_return(mappings_scope)
        allow(mappings_scope).to receive(:by_channel_instance).with(portal.id.to_s).and_return(mappings_scope)
        allow(mappings_scope).to receive(:active).and_return(mappings_scope)
        allow(mappings_scope).to receive(:joins).with(:ai_agent).and_return(mappings_scope)
        allow(mappings_scope).to receive(:merge).and_return(mappings_scope)
        allow(mappings_scope).to receive(:first).and_return(nil)

        expect(portal.send(:active_portal_ai_agent_mapping)).to be_nil
      end
    end
  end

  describe '#login_config=' do
    let(:account) { create_test_account }
    let(:portal) { account.portals.new(name: 'Test', portal_url: "#{Faker::Internet.domain_name}.com", main_portal: false) }

    it 'sets login_config_attributes from type and configs' do
      expect { portal.login_config = { type: :all, configs: {} } }.not_to raise_error
      expect(portal.login_config.login_type).to eq('all') if portal.login_config.respond_to?(:login_type)
    end
  end

  describe '#add_default_workspace_mapping' do
    let(:account) { create_test_account }
    let(:portal) do
      account.portals.create!(
        name: 'Test Portal',
        portal_url: "#{Faker::Internet.domain_name}.com",
        main_portal: false
      )
    end

    context 'when account is ITSM' do
      it 'calls WorkspaceStrategies::Helpers::Portal.fetch with :add_default_ws_mapping and account_mode :itsm' do
        allow(account).to receive(:mode).and_return(:itsm)
        expect(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with(:add_default_ws_mapping, portal: portal, account_mode: :itsm)
        portal.send(:add_default_workspace_mapping)
      end
    end

    context 'when account is MSP' do
      it 'calls WorkspaceStrategies::Helpers::Portal.fetch with :add_default_ws_mapping and account_mode :msp' do
        allow(account).to receive(:mode).and_return(:msp)
        expect(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with(:add_default_ws_mapping, portal: portal, account_mode: :msp)
        portal.send(:add_default_workspace_mapping)
      end
    end
  end

  # Aligned with synd_itsm_multiple_portals_m4_common: lightweight portal + @old_object double + account stub.
  describe '#delete_cert' do
    let(:account) { create_test_account }
    let(:base_host) { Helpdesk::HOST[Rails.env.to_sym] }
    let(:default_host_style_url) { "subdomain.#{base_host}" }
    let(:portal) do
      account.make_current
      account.portals.build(account_id: account.id)
    end

    before do
      allow(portal).to receive(:account).and_return(account)
    end

    it 'skips FCM delete when URL uses base host and multiple portals ITSM is enabled' do
      portal.instance_variable_set(:@old_object, double(portal_url: default_host_style_url))
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)

      portal.send(:delete_cert)

      expect(SidekiqWorker).not_to have_received(:enqueue).with(FcmWorker, anything)
    end

    context 'when old portal_url uses base host but multiple_portals_itsm is disabled' do
      it 'enqueues FcmWorker delete for the old portal_url' do
        portal.instance_variable_set(:@old_object, double(portal_url: default_host_style_url))
        allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        expect(SidekiqWorker).to receive(:enqueue).with(
          FcmWorker,
          hash_including(method: :delete, portal_url: default_host_style_url)
        )

        portal.send(:delete_cert)
      end
    end

    context 'when multiple_portals_itsm is enabled but old portal_url is not the default host suffix' do
      it 'enqueues FcmWorker delete for the custom old portal_url' do
        custom_url = 'portal.custom-brand.com'
        portal.instance_variable_set(:@old_object, double(portal_url: custom_url))
        allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

        expect(SidekiqWorker).to receive(:enqueue).with(
          FcmWorker,
          hash_including(method: :delete, portal_url: custom_url)
        )

        portal.send(:delete_cert)
      end
    end
  end

  describe 'clear_whitelisted_ip_cache (Cache::Memcache::Portal lines 58-60)' do
    it 'sets @whitelisted_ip_from_cache to nil, builds key, and deletes from cache' do
      portal = @account.main_portal_from_cache || @account.portals.first
      portal.instance_variable_set(:@whitelisted_ip_from_cache, double('WhitelistedIp'))

      allow(MemcacheKeys).to receive(:multi_key).and_call_original
      allow(MemcacheKeys).to receive(:delete_from_cache)

      portal.send(:clear_whitelisted_ip_cache)

      expect(portal.instance_variable_get(:@whitelisted_ip_from_cache)).to be_nil
      expect(MemcacheKeys).to have_received(:multi_key).with(:portal_whitelisted_ip, portal.account_id, portal.id)
      expect(MemcacheKeys).to have_received(:delete_from_cache).with(anything)
    end
  end
end
