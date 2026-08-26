# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::UserMappingsUpdateWorker, type: :worker do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :portal_users }
    it { is_expected.to be_retryable 6 }
  end

  describe '#perform' do
    let(:worker) { described_class.new }
    let(:portal_id) { 101 }
    let(:portal) { instance_double(Portal) }

    before do
      allow(worker).to receive(:set_args_context) do
        worker.instance_variable_set(:@portal_id, portal_id)
        worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
        worker.instance_variable_set(:@enqueued_login_config_updated_at, 123)
        worker.instance_variable_set(:@access_changed_from_login_type_all, false)
      end
      allow(worker).to receive(:acquire_lock).and_return(true)
      allow(Portal).to receive(:find_by).and_return(portal)
    end

    it 'processes users and releases lock for fresh login config' do
      login_config = instance_double(Portal::LoginConfig, updated_at: Time.zone.at(123))
      allow(login_config).to receive(:login_type_all?).and_return(false)
      allow(Portal::LoginConfig).to receive(:find_by).and_return(login_config)
      allow(worker).to receive(:process_users)
      allow(worker).to receive(:send_mapping_success_email)

      expect(worker).to receive(:release_lock).with(a_string_matching(/portal_user_mapper:\d+:101/))
      worker.perform(portal_id: portal_id, method: :reconcile, login_config_updated_at: 123)
      expect(worker).to have_received(:process_users)
      expect(worker).to have_received(:send_mapping_success_email)
    end

    it 're-enqueues with latest info when login config is stale' do
      latest_login_config = instance_double(Portal::LoginConfig, updated_at: Time.zone.at(456), login_type_all?: true)
      allow(Portal::LoginConfig).to receive(:find_by).and_return(latest_login_config)
      allow(worker).to receive(:raise_if_stale_login_config!)
        .and_raise(described_class::StaleLoginConfigError.new(latest_login_config: latest_login_config))

      worker.instance_variable_set(:@current_user_id, 99)
      allow(worker).to receive(:set_args_context) do
        worker.instance_variable_set(:@portal_id, portal_id)
        worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
        worker.instance_variable_set(:@enqueued_login_config_updated_at, 123)
        worker.instance_variable_set(:@current_user_id, 99)
        worker.instance_variable_set(:@access_changed_from_login_type_all, false)
      end

      expect(SidekiqWorker).to receive(:enqueue).with(
        described_class,
        hash_including(
          portal_id: portal_id,
          method: described_class::ACTIONS[:remove],
          login_config_updated_at: 456,
          current_user_id: 99
        )
      )
      expect(worker).to receive(:release_lock).with(a_string_matching(/portal_user_mapper:\d+:101/))

      worker.perform(portal_id: portal_id, method: :reconcile, login_config_updated_at: 123)
    end
  end

  describe '#process_users' do
    let(:worker) { described_class.new }
    let(:portal_id) { 101 }
    let(:login_config) { instance_double(Portal::LoginConfig, updated_at: Time.zone.at(123), account_id: 55, portal_id: portal_id) }
    let(:base_scope) { instance_double(ActiveRecord::Relation) }
    let(:preloaded_scope) { instance_double(ActiveRecord::Relation) }
    let(:filtered_scope) { instance_double(ActiveRecord::Relation) }

    before do
      worker.instance_variable_set(:@portal_id, portal_id)
      worker.instance_variable_set(:@portal, instance_double(Portal))
      worker.instance_variable_set(:@login_config, login_config)
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
      worker.instance_variable_set(:@enqueued_login_config_updated_at, 123)
      worker.instance_variable_set(:@access_changed_from_login_type_all, false)

      allow(worker).to receive(:users_scope_for_action).and_return(base_scope)
      allow(base_scope).to receive(:preload).with(:user_portal_mapping).and_return(preloaded_scope)
      allow(worker).to receive(:last_processed_user_id).and_return(nil)
      allow(preloaded_scope).to receive(:find_in_batches)

      allow(worker).to receive(:raise_if_stale_login_config!)
      allow(worker).to receive(:portal_accessible_for?).and_return(true)
      allow(worker).to receive(:portal_mapped?).and_return(false)
      allow(worker).to receive(:user_portal_version).and_return(999)
      allow(worker).to receive(:freshid_user_entry).and_return({ uid: 'freshid-user' })
      allow(worker).to receive(:sync_updates)
    end

    it 'syncs once every five batches and once at end' do
      yielded_users = (1..5).map do |id|
        instance_double(User, id: id, updated_at: Time.zone.at(100)).tap do |user|
          allow(user).to receive(:user_portal_mapping).and_return(nil)
        end
      end
      allow(preloaded_scope).to receive(:find_in_batches).and_yield([yielded_users[0]])
                                                      .and_yield([yielded_users[1]])
                                                      .and_yield([yielded_users[2]])
                                                      .and_yield([yielded_users[3]])
                                                      .and_yield([yielded_users[4]])

      worker.send(:process_users)

      expect(worker).to have_received(:sync_updates).twice
    end

    it 'resumes from checkpoint by filtering users with id greater than last processed id' do
      allow(worker).to receive(:last_processed_user_id).and_return(45)
      allow(preloaded_scope).to receive(:where).with('users.id > ?', 45).and_return(filtered_scope)
      allow(filtered_scope).to receive(:find_in_batches)

      worker.send(:process_users)

      expect(preloaded_scope).to have_received(:where).with('users.id > ?', 45)
      expect(filtered_scope).to have_received(:find_in_batches).with(batch_size: described_class::BATCH_SIZE)
    end
  end

  describe '#sync_updates' do
    let(:worker) { described_class.new }
    let(:login_config) { instance_double(Portal::LoginConfig, updated_at: Time.zone.at(123), account_id: 55, portal_id: 101) }
    let(:user) { instance_double(User, id: 77) }
    let(:staged_db_updates) { [{ action: :add, user: user, user_portal_mapping: nil, version: 999 }] }
    let(:add_entries) { [{ uid: 'add-user' }] }
    let(:remove_entries) { [] }

    before do
      worker.instance_variable_set(:@portal_id, 101)
      worker.instance_variable_set(:@login_config, login_config)
      worker.instance_variable_set(:@enqueued_login_config_updated_at, 123)
      allow(worker).to receive(:sync_with_freshid)
      allow(worker).to receive(:write_staged_changes)
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    it 'calls FreshID sync, writes staged changes, and stores checkpoint' do
      worker.send(:sync_updates, add_entries: add_entries, remove_entries: remove_entries, staged_db_updates: staged_db_updates)

      expect(worker).to have_received(:sync_with_freshid).with(add_entries: add_entries, remove_entries: remove_entries)
      expect(worker).to have_received(:write_staged_changes).with(staged_db_updates)
      expect(BaseRedis).to have_received(:set_key_and_expiry).with('user_portal_mapper:55:101:123', 77)
      expect(add_entries).to be_empty
      expect(remove_entries).to be_empty
      expect(staged_db_updates).to be_empty
    end
  end

  describe '#process_users action branches' do
    let(:worker) { described_class.new }
    let(:portal_id) { 101 }
    let(:portal) { instance_double(Portal) }
    let(:login_config) { instance_double(Portal::LoginConfig, updated_at: Time.zone.at(123), account_id: 55, portal_id: portal_id) }
    let(:users_scope) { instance_double(ActiveRecord::Relation) }
    let(:preloaded_scope) { instance_double(ActiveRecord::Relation) }

    before do
      worker.instance_variable_set(:@portal_id, portal_id)
      worker.instance_variable_set(:@portal, portal)
      worker.instance_variable_set(:@login_config, login_config)
      worker.instance_variable_set(:@enqueued_login_config_updated_at, 123)
      worker.instance_variable_set(:@access_changed_from_login_type_all, false)

      allow(worker).to receive(:raise_if_stale_login_config!)
      allow(worker).to receive(:users_scope_for_action).and_return(users_scope)
      allow(users_scope).to receive(:preload).with(:user_portal_mapping).and_return(preloaded_scope)
      allow(worker).to receive(:last_processed_user_id).and_return(nil)
      allow(worker).to receive(:sync_with_freshid)
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    it 'ACTIONS[:create] creates mapping only for accessible users' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:create])
      freshid_calls = []
      accessible_user = instance_double(User, id: 1, updated_at: Time.zone.at(110))
      inaccessible_user = instance_double(User, id: 2, updated_at: Time.zone.at(111))
      allow(accessible_user).to receive(:user_portal_mapping).and_return(nil)
      allow(inaccessible_user).to receive(:user_portal_mapping).and_return(nil)
      allow(accessible_user).to receive(:sync_portal_mappings_with_search_service)
      allow(inaccessible_user).to receive(:sync_portal_mappings_with_search_service)

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([accessible_user, inaccessible_user])
      allow(worker).to receive(:portal_accessible_for?) do |user:, **|
        user.id == accessible_user.id
      end
      allow(worker).to receive(:portal_mapped?).and_return(false)
      allow(worker).to receive(:user_portal_version).and_return(999)
      allow(worker).to receive(:freshid_user_entry).and_return({ uid: 'freshid-user' })
      allow(worker).to receive(:sync_with_freshid) do |add_entries:, remove_entries:|
        freshid_calls << {
          add_entries: add_entries.map(&:dup),
          remove_entries: remove_entries.map(&:dup)
        }
      end
      allow(worker).to receive(:add_portal_to_user_mapping) do |user:, **|
        worker.send(:run_add_callbacks, user: user)
      end

      worker.send(:process_users)

      expect(worker).to have_received(:add_portal_to_user_mapping).with(
        user: accessible_user,
        user_portal_mapping: nil,
        portal_id: portal_id,
        version: 999
      )
      expect(worker).not_to have_received(:add_portal_to_user_mapping).with(
        hash_including(user: inaccessible_user)
      )
      expect(accessible_user).to have_received(:sync_portal_mappings_with_search_service)
      expect(inaccessible_user).not_to have_received(:sync_portal_mappings_with_search_service)
      expect(freshid_calls.any? { |call| call[:add_entries].any? { |entry| entry[:uid] == 'freshid-user' } }).to eq(true)
    end

    it 'ACTIONS[:reconcile] removes inaccessible mapped users and resets token with dependent sync' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
      freshid_calls = []
      mapped_user = instance_double(User, id: 11, updated_at: Time.zone.at(112))
      mapping = instance_double(UserPortalMapping, portal_ids: [portal_id], portal_versions: { portal_id.to_s => 777 })
      allow(mapped_user).to receive(:user_portal_mapping).and_return(mapping)
      allow(mapped_user).to receive(:reset_persistence_token!)
      allow(mapped_user).to receive(:sync_portal_mappings_with_search_service)

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([mapped_user])
      allow(worker).to receive(:portal_accessible_for?).and_return(false)
      allow(worker).to receive(:portal_mapped?).and_return(true)
      allow(worker).to receive(:user_portal_version).and_return(999)
      allow(worker).to receive(:freshid_user_entry).and_return({ uid: 'mapped-user' })
      allow(worker).to receive(:sync_with_freshid) do |add_entries:, remove_entries:|
        freshid_calls << {
          add_entries: add_entries.map(&:dup),
          remove_entries: remove_entries.map(&:dup)
        }
      end
      allow(worker).to receive(:remove_portal_from_user_mapping) do |user:, **|
        worker.send(:run_remove_callbacks, user: user)
      end

      worker.send(:process_users)

      expect(worker).to have_received(:remove_portal_from_user_mapping).with(
        user: mapped_user,
        user_portal_mapping: mapping,
        portal_id: portal_id
      )
      expect(mapped_user).to have_received(:reset_persistence_token!)
      expect(mapped_user).to have_received(:sync_portal_mappings_with_search_service)
      expect(freshid_calls.any? { |call| call[:remove_entries].any? { |entry| entry[:uid] == 'mapped-user' } }).to eq(true)
    end

    it 'ACTIONS[:reconcile] updates mapping for accessible unmapped users and triggers dependent sync' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
      user = instance_double(User, id: 21, updated_at: Time.zone.at(120))
      mapping = instance_double(UserPortalMapping, portal_ids: [], portal_versions: {})
      allow(user).to receive(:user_portal_mapping).and_return(mapping)
      allow(user).to receive(:sync_portal_mappings_with_search_service)

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([user])
      allow(worker).to receive(:portal_accessible_for?).and_return(true)
      allow(worker).to receive(:portal_mapped?).and_return(false)
      allow(worker).to receive(:user_portal_version).and_return(888)
      allow(worker).to receive(:freshid_user_entry).and_return({ uid: 'reconcile-user' })
      allow(worker).to receive(:add_portal_to_user_mapping) do |user:, **|
        worker.send(:run_add_callbacks, user: user)
      end

      worker.send(:process_users)

      expect(worker).to have_received(:add_portal_to_user_mapping).with(
        user: user,
        user_portal_mapping: mapping,
        portal_id: portal_id,
        version: 888
      )
      expect(user).to have_received(:sync_portal_mappings_with_search_service)
    end

    it 'ACTIONS[:reconcile] with access_changed_from_login_type_all syncs FreshID even when entry exists' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
      worker.instance_variable_set(:@access_changed_from_login_type_all, true)
      freshid_calls = []
      user = instance_double(User, id: 31, updated_at: Time.zone.at(130))
      mapping = instance_double(UserPortalMapping, portal_ids: [portal_id], portal_versions: { portal_id.to_s => 555 })
      allow(user).to receive(:user_portal_mapping).and_return(mapping)

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([user])
      allow(worker).to receive(:portal_accessible_for?).and_return(true)
      allow(worker).to receive(:portal_mapped?).and_return(true)
      allow(worker).to receive(:freshid_user_entry).and_return({ uid: 'existing-user' })
      allow(worker).to receive(:sync_with_freshid) do |add_entries:, remove_entries:|
        freshid_calls << {
          add_entries: add_entries.map(&:dup),
          remove_entries: remove_entries.map(&:dup)
        }
      end
      allow(worker).to receive(:add_portal_to_user_mapping)

      worker.send(:process_users)

      expect(worker).not_to have_received(:add_portal_to_user_mapping)
      expect(freshid_calls.any? { |call| call[:add_entries].any? { |entry| entry[:uid] == 'existing-user' } }).to eq(true)
    end

    it 'ACTIONS[:reconcile] with access_changed_from_login_type_all runs remove callbacks for inaccessible user without entry' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:reconcile])
      worker.instance_variable_set(:@access_changed_from_login_type_all, true)
      user = instance_double(User, id: 41, updated_at: Time.zone.at(140), user_portal_mapping: nil)
      allow(user).to receive(:reset_persistence_token!)
      allow(user).to receive(:sync_portal_mappings_with_search_service)

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([user])
      allow(worker).to receive(:portal_accessible_for?).and_return(false)
      allow(worker).to receive(:portal_mapped?).and_return(false)

      worker.send(:process_users)

      expect(user).to have_received(:sync_portal_mappings_with_search_service)
      expect(user).to have_received(:reset_persistence_token!)
    end

    it 'ACTIONS[:remove] removes mapping and triggers token reset and dependent sync' do
      worker.instance_variable_set(:@user_portal_mapping_action, described_class::ACTIONS[:remove])
      user = instance_double(User, id: 51, updated_at: Time.zone.at(150))
      mapping = instance_double(UserPortalMapping, portal_ids: [portal_id], portal_versions: { portal_id.to_s => 321 })
      allow(user).to receive(:user_portal_mapping).and_return(mapping)
      allow(user).to receive(:reset_persistence_token!)
      allow(user).to receive(:sync_portal_mappings_with_search_service)
      allow(worker).to receive(:remove_portal_from_user_mapping) do |user:, **|
        worker.send(:run_remove_callbacks, user: user)
      end

      allow(preloaded_scope).to receive(:find_in_batches).and_yield([user])
      allow(worker).to receive(:portal_mapped?).and_return(true)

      worker.send(:process_users)

      expect(worker).to have_received(:remove_portal_from_user_mapping).with(
        user: user,
        user_portal_mapping: mapping,
        portal_id: portal_id
      )
      expect(user).to have_received(:reset_persistence_token!)
      expect(user).to have_received(:sync_portal_mappings_with_search_service)
    end
  end

  describe '#send_mapping_success_email' do
    let(:worker) { described_class.new }
    let(:portal) { instance_double(Portal, name: 'Help Portal', full_url: 'https://help.example.com') }
    let(:admin) { instance_double(User, id: 7, email: 'admin@example.com', active?: true) }
    let(:account) { instance_double(Account) }
    let(:login_config) { instance_double(Portal::LoginConfig, login_type_specific?: true) }

    before do
      worker.instance_variable_set(:@portal, portal)
      worker.instance_variable_set(:@login_config, login_config)
      worker.instance_variable_set(:@portal_id, 101)
      worker.instance_variable_set(:@current_user_id, 7)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:users).and_return(double(find_by: admin))
      allow(worker).to receive(:should_send_mapping_success_email?).and_return(true)
    end

    it 'enqueues portal_user_mapping_success email to the admin' do
      expect(UserNotifier).to receive(:send_with_sidekiq).with(
        :portal_user_mapping_success,
        account,
        admin,
        portal
      )

      worker.send(:send_mapping_success_email)
    end

    it 'does not enqueue when admin is inactive' do
      allow(admin).to receive(:active?).and_return(false)

      expect(UserNotifier).not_to receive(:send_with_sidekiq)

      worker.send(:send_mapping_success_email)
    end

    it 'logs and does not raise when mail delivery fails' do
      allow(UserNotifier).to receive(:send_with_sidekiq).and_raise(StandardError, 'mail error')
      allow(Rails.logger).to receive(:error)

      expect { worker.send(:send_mapping_success_email) }.not_to raise_error
      expect(Rails.logger).to have_received(:error).with(/Failed to send mapping success email/)
    end

    it 'does not enqueue when current_user_id is blank' do
      worker.instance_variable_set(:@current_user_id, nil)

      expect(UserNotifier).not_to receive(:send_with_sidekiq)

      worker.send(:send_mapping_success_email)
    end

    it 'does not enqueue when admin email is blank' do
      allow(admin).to receive(:email).and_return('')

      expect(UserNotifier).not_to receive(:send_with_sidekiq)

      worker.send(:send_mapping_success_email)
    end
  end

  describe '#set_args_context' do
    let(:worker) { described_class.new }

    before do
      allow(worker).to receive(:access_changed_from_all?).and_return(false)
    end

    it 'assigns @current_user_id from args when present' do
      worker.send(
        :set_args_context,
        portal_id: 101,
        method: :reconcile,
        login_config_updated_at: 999,
        current_user_id: 42
      )

      expect(worker.instance_variable_get(:@current_user_id)).to eq(42)
    end

    it 'assigns @current_user_id as nil when arg is absent' do
      worker.send(
        :set_args_context,
        portal_id: 101,
        method: :reconcile,
        login_config_updated_at: 999
      )

      expect(worker.instance_variable_get(:@current_user_id)).to be_nil
    end
  end

  describe '#re_enque_job_with_updated_info' do
    let(:worker) { described_class.new }

    before do
      worker.instance_variable_set(:@portal_id, 101)
      worker.instance_variable_set(:@enqueued_login_config_updated_at, 999)
      worker.instance_variable_set(:@current_user_id, 5)
    end

    it 'enqueues with login_config_updated_at: 0 when login_config is nil' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        described_class,
        hash_including(
          portal_id: 101,
          method: described_class::ACTIONS[:remove],
          login_config_updated_at: 0,
          current_user_id: 5
        )
      )

      worker.send(:re_enque_job_with_updated_info, login_config: nil)
    end
  end

end
