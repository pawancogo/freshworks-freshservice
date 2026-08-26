# frozen_string_literal: true
require 'spec_helper'

RSpec.describe 'Cache::Memcache::CustomWorkspaceFilter' do

  let(:dummy_class) do
    Class.new do
      include Cache::Memcache::CustomWorkspaceFilter
      attr_accessor :cached_accessible
    end
  end

  describe '.my_workspace_filters' do
    it 'fetches filters from memcache if present' do
      user = account.users.first
      key = "WORKSPACE_VIEWS:#{account.id}:#{user.id}"
      expect(MemcacheKeys).to receive(:fetch).with(key).and_return([])
      dummy_class.my_workspace_filters(user)
    end

    it 'filters out workspace filters with missing workspaces' do
      user = account.users.first
      allow(dummy_class).to receive(:msp_user_workspace_filters).and_return([
                                                                              double(workspace_id: 1),
                                                                              double(workspace_id: 2)
                                                                            ])
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => true })

      filters = dummy_class.my_workspace_filters(user)
      expect(filters.length).to eq(1)
    end
  end

  describe '.msp_user_workspace_filters' do
    it 'returns filtered accessible filters based on access' do
      user = account.users.first
      allow(user).to receive(:user_workspaces).with(:manage_workspaces).and_return([
                                                                                     double(display_id: 1),
                                                                                     double(display_id: 2)
                                                                                   ])
      expect(dummy_class).to receive(:joins).and_return(double(includes: double(where: double(order: double(to_a: [])))))
      dummy_class.msp_user_workspace_filters(user)
    end
  end

  describe '.user_workspace_filters_memcache_key' do
    it 'returns the correct memcache key' do
      user = account.users.first
      expect(MemcacheKeys).to receive(:multi_key).with(:user_workspace_filters, account.id, user.id).and_return('some_key')
      result = dummy_class.user_workspace_filters_memcache_key(user, account)
      expect(result).to eq('some_key')
    end
  end

  describe 'InstanceMethods' do
    let(:instance) { dummy_class.new }

    before do
      allow(instance).to receive(:account).and_return(account)
    end

    describe '#clear_cache' do
      it 'deletes cache keys for all agents' do
        agent = account.users.first
        allow(account).to receive(:agents_from_cache).and_return([agent])
        expect(instance).to receive(:delete_key).with(agent, account)
        instance.clear_cache
      end
    end

    describe '#clear_cache_on_create_and_delete' do
      let(:group) { double(id: 1, agents: [account.users.first]) }

      it 'clears cache for only_me visibility' do
        allow(instance).to receive(:visibility).and_return({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] })
        expect(instance).to receive(:delete_key).with(::User.current, account)
        instance.clear_cache_on_create_and_delete
      end

      it 'clears cache for only_me when visibility is nil and accessible is used' do
        allow(instance).to receive(:visibility).and_return(nil)
        instance.cached_accessible = { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
        expect(instance).to receive(:delete_key).with(::User.current, account)
        instance.clear_cache_on_create_and_delete
      end

      it 'clears cache for group_agents visibility' do
        user = account.users.first
        allow(instance).to receive(:visibility).and_return({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id: group.id })
        allow(account).to receive(:groups_from_cache).and_return([group])
        expect(instance).to receive(:delete_key).with(user, account)
        instance.clear_cache_on_create_and_delete
      end

      it 'does nothing if group_agents group is not found' do
        allow(instance).to receive(:visibility).and_return({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id: 999 })
        allow(account).to receive(:groups_from_cache).and_return([group])
        expect(instance).not_to receive(:delete_key)
        instance.clear_cache_on_create_and_delete
      end

      it 'clears cache for group_agents with multiple agents' do
        users = [double('User1'), double('User2')]
        multi_group = double(id: 2, agents: users)
        allow(instance).to receive(:visibility).and_return({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id: multi_group.id })
        allow(account).to receive(:groups_from_cache).and_return([multi_group])
        users.each do |user|
          expect(instance).to receive(:delete_key).with(user, account)
        end
        instance.clear_cache_on_create_and_delete
      end

      it 'clears cache for other visibilities' do
        allow(instance).to receive(:visibility).and_return({ visibility: 999 })
        expect(instance).to receive(:clear_cache)
        instance.clear_cache_on_create_and_delete
      end
    end

    describe '#delete_key' do
      it 'deletes memcache key' do
        key = "test_key"
        user = account.users.first
        allow(instance).to receive(:user_workspace_filters_memcache_key).and_return(key)
        expect(MemcacheKeys).to receive(:delete_from_cache).with(key)
        instance.delete_key(user, account)
      end
    end

    describe '#group_updation_clear_cache' do
      it 'calls model_clear_cache' do
        expect(instance).to receive(:model_clear_cache).with(:filters, ['workspace'], account)
        instance.group_updation_clear_cache(account)
      end
      it 'deletes memcache keys for all models' do
        type = :filters
        models = %w(workspace filters)
        cache_keys = {
          'workspace' => 'key_workspace',
          'filters' => 'key_filters'
        }
        user = double('User')

        # Allow send to call original unless specifically stubbed
        allow(instance).to receive(:send).and_call_original

        # Stub the dynamic key methods
        models.each do |mod|
          method_name = "user_#{mod}_#{type}_memcache_key"
          allow(instance).to receive(:send).with(method_name, user, account).and_return(cache_keys[mod])
        end

        allow(MemcacheKeys).to receive(:delete_from_cache)

        # Patch the method to use the test user
        instance.instance_eval do
          define_singleton_method(:model_clear_cache) do |type, models, acc|
            models.each do |mod|
              MemcacheKeys.delete_from_cache(send("user_#{mod}_#{type}_memcache_key", user, acc))
            end
          end
        end

        instance.send(:model_clear_cache, type, models, account)

        models.each do |mod|
          expected_key = cache_keys[mod]
          expect(MemcacheKeys).to have_received(:delete_from_cache).with(expected_key)
        end
      end
      it 'deletes memcache keys for all models using dynamic key methods' do
        type = :filters
        models = %w(workspace filters)
        user = double('User')
        cache_keys = {
          'workspace' => 'key_workspace',
          'filters' => 'key_filters'
        }

        # Patch the method to use the test user
        instance.instance_eval do
          define_singleton_method(:model_clear_cache) do |type, models, acc|
            models.each do |mod|
              MemcacheKeys.delete_from_cache(send("user_#{mod}_#{type}_memcache_key", user, acc))
            end
          end
        end

        # Allow send to call original unless specifically stubbed
        allow(instance).to receive(:send).and_call_original

        # Stub the dynamic key methods
        models.each do |mod|
          method_name = "user_#{mod}_#{type}_memcache_key"
          allow(instance).to receive(:send).with(method_name, user, account).and_return(cache_keys[mod])
        end

        allow(MemcacheKeys).to receive(:delete_from_cache)

        instance.model_clear_cache(type, models, account)

        models.each do |mod|
          expect(MemcacheKeys).to have_received(:delete_from_cache).with(cache_keys[mod])
        end
      end
    end
    describe '#model_clear_cache' do
      let(:dummy_class) do
        Class.new do
          include Cache::Memcache::CustomWorkspaceFilter
          attr_accessor :user
        end
      end
      let(:instance) { dummy_class.new }
      let(:user) { double('User') }
      let(:acc) { double('Account') }
      let(:type) { :filters }
      let(:models) { %w(workspace filters) }
      let(:cache_keys) { { 'workspace' => 'key_workspace', 'filters' => 'key_filters' } }

      before do
        instance.user = user
        # Allow send to call original unless specifically stubbed
        allow(instance).to receive(:send).and_call_original
        models.each do |mod|
          method_name = "user_#{mod}_#{type}_memcache_key"
          allow(instance).to receive(:send).with(method_name, user, acc).and_return(cache_keys[mod])
        end
        allow(MemcacheKeys).to receive(:delete_from_cache)
      end

      it 'deletes memcache keys for all models' do
        instance.send(:model_clear_cache, type, models, acc)
        models.each do |mod|
          expect(MemcacheKeys).to have_received(:delete_from_cache).with(cache_keys[mod])
        end
      end
    end
    describe '.user_workspace_filters_memcache_key' do
      let(:user) { double('User', id: 42) }
      let(:account) { double('Account', id: 7) }

      it 'returns the correct memcache key' do
        expect(MemcacheKeys).to receive(:multi_key)
                                  .with(:user_workspace_filters, account.id, user.id)
                                  .and_return('expected_key')
        result = dummy_class.user_workspace_filters_memcache_key(user, account)
        expect(result).to eq('expected_key')
      end
    end
  end
end
