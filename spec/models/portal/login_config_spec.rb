# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::LoginConfig, type: :model do
  subject(:login_config) { described_class.new(login_type: login_type) }

  describe '#should_delete_user_portal_mappings?' do
    subject(:should_delete_user_portal_mappings) { login_config.send(:should_delete_user_portal_mappings?) }

    let(:current_account) { @account }

    before do
      allow(Account).to receive(:current).and_return(current_account)
      allow(current_account).to receive(:multiple_portals_itsm_enabled?).and_return(multiple_portals_enabled) if current_account.present?
    end

    context 'when feature is enabled and login type is specific' do
      let(:login_type) { :specific }
      let(:multiple_portals_enabled) { true }

      it 'returns true' do
        expect(should_delete_user_portal_mappings).to be true
      end
    end

    context 'when feature is enabled and login type is all' do
      let(:login_type) { :all }
      let(:multiple_portals_enabled) { true }

      it 'returns false' do
        expect(should_delete_user_portal_mappings).to be false
      end
    end

    context 'when feature is disabled and login type is specific' do
      let(:login_type) { :specific }
      let(:multiple_portals_enabled) { false }

      it 'returns false' do
        expect(should_delete_user_portal_mappings).to be false
      end
    end

    context 'when current account is nil' do
      let(:login_type) { :specific }
      let(:current_account) { nil }
      let(:multiple_portals_enabled) { false }

      it 'returns nil' do
        expect(should_delete_user_portal_mappings).to be_nil
      end
    end
  end

  let(:portal) do
    p = Portal.new(name: 'P', account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com")
    allow(p).to receive(:create_cert).and_return(true)
    allow(p).to receive(:enqueue_ssl_status_poller).and_return(true)
    p.save!
    p
  end

  describe '#specific_users_feature_check' do
    context 'when login_type is specific and multiple_portals_itsm is not included (lines 26 else, 28)' do
      it 'adds login_type error and does not return early' do
        login_config = Portal::LoginConfig.new(account_id: @account.id, portal_id: portal.id, login_type: :specific)

        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(false)

        expect(login_config).not_to be_valid
        expect(login_config.errors[:login_type]).to include(I18n.t('errors.admin.products.portal.specific_users_not_allowed'))
      end
    end

    context 'when login_type is specific and multiple_portals_itsm is included' do
      it 'does not add error (early return)' do
        login_config = Portal::LoginConfig.new(account_id: @account.id, portal_id: portal.id, login_type: :specific)

        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)

        expect(login_config).to be_valid
      end

      it 'adds error (early return)' do
        login_config = Portal::LoginConfig.new(account_id: @account.id, portal_id: portal.id, login_type: :specific)

        allow(Account).to receive(:current).and_return(nil)
        allow(@account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(true)

        expect(login_config).not_to be_valid
      end
    end
  end

  describe '#persist_login_type_switched_from_all' do
    let(:login_config) do
      Portal::LoginConfig.find_or_initialize_by(account_id: @account.id, portal_id: portal.id).tap do |lc|
        lc.login_type = :all
        lc.save!
      end
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when login_type changed from all to specific' do
      it 'sets Redis key with expiry' do
        allow(login_config).to receive(:saved_change_to_login_type?).with(from: :all, to: :specific).and_return(true)
        allow(BaseRedis).to receive(:set_key_with_expiry)

        login_config.send(:persist_login_type_switched_from_all)

        expect(BaseRedis).to have_received(:set_key_with_expiry).with(
          anything,
          24.hours.to_i,
          anything
        )
      end
    end

    context 'when login_type did not change from all to specific' do
      it 'does not set Redis key' do
        allow(login_config).to receive(:saved_change_to_login_type?).with(from: :all, to: :specific).and_return(false)
        allow(BaseRedis).to receive(:set_key_with_expiry)

        login_config.send(:persist_login_type_switched_from_all)

        expect(BaseRedis).not_to have_received(:set_key_with_expiry)
      end
    end
  end

  describe '#update_user_portal_mappings' do
    let(:enqueued_login_config) do
      Portal::LoginConfig.find_or_initialize_by(account_id: @account.id, portal_id: portal.id).tap do |lc|
        lc.login_type = :specific
        lc.save!
      end
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(enqueued_login_config).to receive(:should_enqueue_user_portal_mapping_worker?).and_return(true)
      allow(enqueued_login_config).to receive(:add_main_portal_playgod_admin_mappings_inline)
      allow(enqueued_login_config).to receive(:persist_login_type_switched_from_all)
      allow(enqueued_login_config).to receive(:acquire_user_portal_mappings_enqueue_lock).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue_in)
    end

    context 'when User.current is nil' do
      before { allow(User).to receive(:current).and_return(nil) }

      it 'enqueues worker with current_user_id: nil' do
        enqueued_login_config.send(:update_user_portal_mappings)

        expect(SidekiqWorker).to have_received(:enqueue_in).with(
          anything,
          Portal::UserMappingsUpdateWorker,
          hash_including(current_user_id: nil)
        )
      end
    end

    context 'when User.current is present' do
      let(:current_user) { instance_double(User, id: 42) }

      before { allow(User).to receive(:current).and_return(current_user) }

      it 'enqueues worker with the current user id' do
        enqueued_login_config.send(:update_user_portal_mappings)

        expect(SidekiqWorker).to have_received(:enqueue_in).with(
          anything,
          Portal::UserMappingsUpdateWorker,
          hash_including(current_user_id: 42)
        )
      end
    end
  end

  describe '#delete_user_portal_mappings' do
    let(:login_config) do
      Portal::LoginConfig.find_or_initialize_by(account_id: @account.id, portal_id: portal.id).tap do |lc|
        lc.login_type = :specific
        lc.save!
      end
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when User.current is nil' do
      before { allow(User).to receive(:current).and_return(nil) }

      it 'enqueues worker with remove action and current_user_id: nil' do
        login_config.send(:delete_user_portal_mappings)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Portal::UserMappingsUpdateWorker,
          hash_including(
            portal_id: login_config.portal_id,
            method: Portal::UserMappingsUpdateWorker::ACTIONS[:remove],
            current_user_id: nil
          )
        )
      end
    end

    context 'when User.current is present' do
      it 'enqueues worker with remove action and current user id' do
        config = login_config
        allow(User).to receive(:current).and_return(instance_double(User, id: 99))

        config.send(:delete_user_portal_mappings)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Portal::UserMappingsUpdateWorker,
          hash_including(
            portal_id: config.portal_id,
            method: Portal::UserMappingsUpdateWorker::ACTIONS[:remove],
            current_user_id: 99
          )
        )
      end
    end
  end
end
