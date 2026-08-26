# frozen_string_literal: true
RSpec.describe Cache::Memcache::User, type: :lib do
  let(:account) { @account }
  let(:user) { account.technicians.first }

  before do
    allow(Rails.logger).to receive(:warn)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#privileged_workspace_from_cache' do
    context 'when er_rbac_fid_read_api feature is enabled (full migration mode)' do
      it 'returns platform cache directly' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(false)

        expect(user).to receive(:privileged_workspace_from_platform_cache).and_return({ manage_tickets: [1, 2, 3] })
        expect(user).not_to receive(:privileged_workspace_from_memcache)

        result = user.privileged_workspace_from_cache
        expect(result).to eq({ manage_tickets: [1, 2, 3] })
      end
    end

    context 'when er_rbac_read_shadow_mode feature is enabled (shadow mode)' do
      it 'calls both platform_cache (for logging) and memcache (for return value)' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        # Shadow mode: loads platform cache for comparison/logging
        expect(user).to receive(:privileged_workspace_from_platform_cache).and_return({ manage_tickets: [1, 2, 3] })
        # But returns memcache data
        expect(user).to receive(:privileged_workspace_from_memcache).and_return({ manage_tickets: [1, 2, 3] })

        result = user.privileged_workspace_from_cache
        expect(result).to eq({ manage_tickets: [1, 2, 3] })
      end

      it 'returns memcache data even if platform cache differs' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        memcache_data = { manage_tickets: [1, 2, 3] }
        platform_data = { manage_tickets: [4, 5, 6] }

        allow(user).to receive(:privileged_workspace_from_platform_cache).and_return(platform_data)
        allow(user).to receive(:privileged_workspace_from_memcache).and_return(memcache_data)

        result = user.privileged_workspace_from_cache
        expect(result).to eq(memcache_data) # Returns old way, not platform
      end
    end

    context 'when both feature flags are disabled (legacy mode)' do
      it 'calls privileged_workspace_from_memcache only' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(false)

        expect(user).to receive(:privileged_workspace_from_memcache)
        expect(user).not_to receive(:privileged_workspace_from_platform_cache)
        user.privileged_workspace_from_cache
      end
    end

    context 'when both flags are enabled (full migration takes precedence)' do
      it 'returns platform cache directly without calling memcache' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        expect(user).to receive(:privileged_workspace_from_platform_cache).and_return({ manage_tickets: [1, 2, 3] })
        expect(user).not_to receive(:privileged_workspace_from_memcache)

        result = user.privileged_workspace_from_cache
        expect(result).to eq({ manage_tickets: [1, 2, 3] })
      end
    end
  end

  describe '#privilege_groups_from_cache_esm' do
    context 'when er_rbac_fid_read_api feature is enabled (full migration mode)' do
      it 'returns platform cache directly' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(false)

        expect(user).to receive(:privilege_groups_from_platform_cache).and_return({ manage_tickets: { 1 => [10, 20] } })
        expect(user).not_to receive(:privilege_groups_from_memcache)

        result = user.privilege_groups_from_cache_esm
        expect(result).to eq({ manage_tickets: { 1 => [10, 20] } })
      end
    end

    context 'when er_rbac_read_shadow_mode feature is enabled (shadow mode)' do
      it 'calls both platform_cache (for logging) and memcache (for return value)' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        # Shadow mode: loads platform cache for comparison/logging
        expect(user).to receive(:privilege_groups_from_platform_cache).and_return({ manage_tickets: { 1 => [10, 20] } })
        # But returns memcache data
        expect(user).to receive(:privilege_groups_from_memcache).and_return({ manage_tickets: { 1 => [10, 20] } })

        result = user.privilege_groups_from_cache_esm
        expect(result).to eq({ manage_tickets: { 1 => [10, 20] } })
      end

      it 'returns memcache data even if platform cache differs' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        memcache_data = { manage_tickets: { 1 => [10, 20] } }
        platform_data = { manage_tickets: { 1 => [30, 40] } }

        allow(user).to receive(:privilege_groups_from_platform_cache).and_return(platform_data)
        allow(user).to receive(:privilege_groups_from_memcache).and_return(memcache_data)

        result = user.privilege_groups_from_cache_esm
        expect(result).to eq(memcache_data) # Returns old way, not platform
      end
    end

    context 'when both feature flags are disabled (legacy mode)' do
      it 'calls privilege_groups_from_memcache only' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(false)

        expect(user).to receive(:privilege_groups_from_memcache)
        expect(user).not_to receive(:privilege_groups_from_platform_cache)
        user.privilege_groups_from_cache_esm
      end
    end

    context 'when both flags are enabled (full migration takes precedence)' do
      it 'returns platform cache directly without calling memcache' do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)

        expect(user).to receive(:privilege_groups_from_platform_cache).and_return({ manage_tickets: { 1 => [10, 20] } })
        expect(user).not_to receive(:privilege_groups_from_memcache)

        result = user.privilege_groups_from_cache_esm
        expect(result).to eq({ manage_tickets: { 1 => [10, 20] } })
      end
    end
  end

  describe '#privileged_workspace_from_platform_cache' do
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_workspaces_platform, account.id, user.id) }
    let(:redis_key) { Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account.id } }
    let(:dummy_privileged_workspaces) do
      {
        manage_tickets: [1, 2, 3],
        view_problems: [1, 4],
        manage_changes: [5, 6]
      }
    end
    let(:memcache_privileged_workspaces) do
      {
        manage_tickets: [1, 2, 3],
        view_problems: [1, 4],
        manage_changes: [5, 6]
      }
    end

    context 'when cache does not exist in redis' do
      it 'successfully returns the fetched data and stores in redis with expiry' do
        BaseRedis.remove_key(redis_key)
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_workspaces).and_return({ data: dummy_privileged_workspaces, version: 10 })
        allow(user).to receive(:privileged_workspace_from_memcache).and_return(memcache_privileged_workspaces)
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
        expect(MemcacheKeys).to receive(:set_with_cas)
        expect(user).to receive(:compare_and_log_caches).with(memcache_privileged_workspaces, dummy_privileged_workspaces, :privileged_workspaces, 10, true, 9)
        result = user.privileged_workspace_from_platform_cache
        expect(result).to eq(dummy_privileged_workspaces)
      end
    end

    context 'when cache exists in memcache' do
      it 'returns the cached value from memcache' do
        allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([dummy_privileged_workspaces, 'cas-token'])
        expect(Users::Permissions::FreshidFetchService).not_to receive(:call)
        expect(MemcacheKeys).not_to receive(:add_or_set)
        expect(user).not_to receive(:compare_and_log_caches)
        result = user.privileged_workspace_from_platform_cache
        expect(result).to eq(dummy_privileged_workspaces)
      ensure
        MemcacheKeys.clear_with_cas(memc_key)
      end
    end

    context 'when privilege_cache_loggers is enabled' do
      it 'logs the loaded platform cache value' do
        allow(Account.current).to receive(:privilege_cache_loggers?).and_return(true)
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_workspaces).and_return({ data: dummy_privileged_workspaces, version: 10 })
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
        allow(user).to receive(:privileged_workspace_from_memcache).and_return(memcache_privileged_workspaces)
        allow(Rails.logger).to receive(:info)
        BaseRedis.remove_key(redis_key)
        result = user.privileged_workspace_from_platform_cache
        expect(result).to eq(dummy_privileged_workspaces)
        expect(Rails.logger).to have_received(:info).with(/privileged_workspaces_from_platform_cache for a:#{user.account_id} u:#{user.id} value:/)
      end
    end
  end

  describe '#privilege_groups_from_platform_cache' do
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_groups_platform, account.id, user.id) }
    let(:redis_key) { Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account.id } }

    let(:dummy_privilege_groups) do
      {
        manage_tickets: { 1 => [10, 20], 2 => [30, 40] },
        view_problems: { 1 => [50, 60] },
        manage_changes: { 3 => [70, 80] }
      }
    end

    let(:memcache_privilege_groups) do
      {
        manage_tickets: { 1 => [10, 20], 2 => [30, 40] },
        view_problems: { 1 => [50, 60] },
        manage_changes: { 3 => [70, 80] }
      }
    end

    context 'when cache does not exist in redis' do
      it 'successfully returns the fetched data and stores in redis with expiry' do
        BaseRedis.remove_key(redis_key)
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_groups).and_return({ data: dummy_privilege_groups, version: 10 })
        allow(user).to receive(:privilege_groups_from_memcache).and_return(memcache_privilege_groups)
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
        expect(MemcacheKeys).to receive(:set_with_cas)
        expect(user).to receive(:compare_and_log_caches).with(memcache_privilege_groups, dummy_privilege_groups, :privilege_groups, 10, true, 9)
        result = user.privilege_groups_from_platform_cache
        expect(result).to eq(dummy_privilege_groups)
      end
    end

    context 'when cache exists in memcache' do
      it 'returns the cached value from memcache' do
        allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([dummy_privilege_groups, 'cas-token'])
        expect(Users::Permissions::FreshidFetchService).not_to receive(:call)
        expect(MemcacheKeys).not_to receive(:add_or_set)
        expect(user).not_to receive(:compare_and_log_caches)
        result = user.privilege_groups_from_platform_cache
        expect(result).to eq(dummy_privilege_groups)
      ensure
        MemcacheKeys.clear_with_cas(memc_key)
      end
    end

    context 'when privilege_cache_loggers is enabled' do
      it 'logs the update message' do
        allow(Account.current).to receive(:privilege_cache_loggers?).and_return(true)
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_groups).and_return({ data: dummy_privilege_groups, version: 10 })
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
        BaseRedis.remove_key(redis_key)
        expect(Rails.logger).to receive(:info).with(/before update @privilege_groups_from_platform_cache/)
        expect(Rails.logger).to receive(:info).with(/privilege_groups_from_platform_cache for a:#{user.account_id} u:#{user.id} value:/)
        result = user.privilege_groups_from_platform_cache
        expect(result).to eq(dummy_privilege_groups)
      end
    end

    context 'when AuthZ version is present but behind local version' do
      before do
        user.remove_instance_variable(:@privilege_groups_from_platform_cache) if user.instance_variable_defined?(:@privilege_groups_from_platform_cache)
        allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([nil, 'cas-token'])
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_groups).and_return({ data: dummy_privilege_groups, version: 5 })
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(10)
        allow(user).to receive(:privilege_groups_from_memcache).and_return(memcache_privilege_groups)
      end

      it 'compares caches then skips write and logs skip message' do
        expect(user).to receive(:compare_and_log_caches).with(
          memcache_privilege_groups,
          dummy_privilege_groups,
          :privilege_groups,
          5,
          false,
          10
        )
        expect(MemcacheKeys).not_to receive(:set_with_cas)
        expect(Rails.logger).to receive(:info).with(
          'Skipping cache for privilege_groups. AuthZ version: 5, Local version: 10'
        )
        result = user.privilege_groups_from_platform_cache
        expect(result).to eq(dummy_privilege_groups)
      end
    end

    context 'when FreshID returns no AuthZ version' do
      before do
        user.remove_instance_variable(:@privilege_groups_from_platform_cache) if user.instance_variable_defined?(:@privilege_groups_from_platform_cache)
        allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([nil, 'cas-token'])
        allow(Users::Permissions::FreshidFetchService).to receive(:call).with(user: user, fetch_type: :user_privileged_groups).and_return({ data: dummy_privilege_groups, version: nil })
        allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(10)
        allow(user).to receive(:privilege_groups_from_memcache).and_return(memcache_privilege_groups)
      end

      it 'does not compare caches and skips write with skip message' do
        expect(user).not_to receive(:compare_and_log_caches)
        expect(MemcacheKeys).not_to receive(:set_with_cas)
        expect(Rails.logger).to receive(:info).with(
          'Skipping cache for privilege_groups. AuthZ version: , Local version: 10'
        )
        result = user.privilege_groups_from_platform_cache
        expect(result).to eq(dummy_privilege_groups)
      end
    end
  end

  describe '#clear_privileged_workspaces_cache' do
    let(:memcache_key) { MemcacheKeys.multi_key(:privileged_workspaces, user.account_id, user.id) }
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_workspaces_platform, user.account_id, user.id) }

    context 'when er_rbac_fid_read_api feature is enabled' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
      end

      it 'clears both memcache and platform cache' do
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memcache_key)
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memc_key)
        user.clear_privileged_workspaces_cache
        expect(MemcacheKeys.get_with_cas(memc_key)).to eq nil
      end

      it 'removes both memcache and platform cache instance variables' do
        # Set up instance variables
        user.instance_variable_set(:@privileged_workspaces_from_cache, { manage_tickets: [1, 2] })
        user.instance_variable_set(:@privileged_workspaces_from_platform_cache, { manage_tickets: [1, 2] })
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memcache_key)
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memc_key)
        user.clear_privileged_workspaces_cache
        expect(user.instance_variable_defined?(:@privileged_workspaces_from_cache)).to be false
        expect(user.instance_variable_defined?(:@privileged_workspaces_from_platform_cache)).to be false
      end
    end
  end

  describe '#clear_privilege_groups_esm_cache' do
    let(:memcache_key) { MemcacheKeys.multi_key(:privilege_groups_esm, user.account_id, user.id) }
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_groups_platform, user.account_id, user.id) }

    context 'when er_rbac_fid_read_api feature is enabled' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
      end

      it 'clears both memcache and platform cache' do
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memcache_key)
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memc_key)
        user.clear_privilege_groups_esm_cache
        expect(MemcacheKeys.get_with_cas(memc_key)).to eq nil
      end

      it 'removes both memcache and platform cache instance variables' do
        # Set up instance variables
        user.instance_variable_set(:@privilege_groups_from_cache, { manage_tickets: { 1 => [50, 60] } })
        user.instance_variable_set(:@privilege_groups_from_platform_cache, { manage_tickets: { 1 => [50, 60] } })
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memcache_key)
        expect(MemcacheKeys).to receive(:clear_with_cas).with(memc_key)
        user.clear_privilege_groups_esm_cache
        expect(user.instance_variable_defined?(:@privilege_groups_from_cache)).to be false
        expect(user.instance_variable_defined?(:@privilege_groups_from_platform_cache)).to be false
      end
    end
  end

  describe '#print_instance_variable' do
    context 'when er_rbac_fid_read_api feature is enabled' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        # Set up instance variables with sample data
        user.instance_variable_set(:@privileged_workspaces_from_platform_cache, { manage_tickets: [1, 2, 3] })
        user.instance_variable_set(:@privilege_groups_from_platform_cache, { manage_tickets: { 1 => [10, 20] } })
        user.instance_variable_set(:@privilege_groups_from_cache, { view_tickets: [4, 5] })
        user.instance_variable_set(:@privileged_workspaces_from_cache, { view_problems: [6, 7] })
        user.instance_variable_set(:@workspace_privileges, { 1 => { privileges_adv: 123 } })
      end

      it 'logs all instance variables including platform cache variables' do
        expect(Rails.logger).to receive(:info).with(/Print Privileged Workspaces From Platform Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Privilge Group From Platform Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Privilge Group From Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Privilged Workspaces From Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Workspace Privieges instance variable/)
        user.print_instance_variable
      end

      it 'logs platform cache variables with correct values' do
        expect(Rails.logger).to receive(:info).with("Print Privileged Workspaces From Platform Cache instance variable = #{user.instance_variable_get(:@privileged_workspaces_from_platform_cache).inspect}")
        expect(Rails.logger).to receive(:info).with("Print Privilge Group From Platform Cache instance variable = #{user.instance_variable_get(:@privilege_groups_from_platform_cache).inspect}")
        expect(Rails.logger).to receive(:info).with("Print Privilge Group From Cache instance variable = #{user.instance_variable_get(:@privilege_groups_from_cache).inspect}")
        expect(Rails.logger).to receive(:info).with("Print Privilged Workspaces From Cache instance variable = #{user.instance_variable_get(:@privileged_workspaces_from_cache).inspect}")
        expect(Rails.logger).to receive(:info).with("Print Workspace Privieges instance variable = #{user.instance_variable_get(:@workspace_privileges).inspect}")
        user.print_instance_variable
      end
    end

    context 'when er_rbac_fid_read_api feature is disabled' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        # Set up instance variables with sample data
        user.instance_variable_set(:@privilege_groups_from_cache, { view_tickets: [4, 5] })
        user.instance_variable_set(:@privileged_workspaces_from_cache, { view_problems: [6, 7] })
        user.instance_variable_set(:@workspace_privileges, { 1 => { privileges_adv: 123 } })
      end

      it 'logs all instance variables except platform cache variables' do
        expect(Rails.logger).not_to receive(:info).with(/Print Privileged Workspaces From Platform Cache instance variable/)
        expect(Rails.logger).not_to receive(:info).with(/Print Privilge Group From Platform Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Privilge Group From Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Privilged Workspaces From Cache instance variable/)
        expect(Rails.logger).to receive(:info).with(/Print Workspace Privieges instance variable/)
        user.print_instance_variable
      end
    end
  end

  describe '#compare_and_log_caches' do
    before do
      allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
    end

    context 'when caches match' do
      let(:memcache) { { manage_tickets: [1, 2, 3] } }
      let(:platform_cache) { { manage_tickets: [1, 2, 3] } }

      it 'returns true and does not log warnings' do
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be true
        expect(Rails.logger).not_to have_received(:warn)
      end
    end

    context 'when only helpdesk_actions differs between caches' do
      it 'ignores helpdesk_actions for privileged_workspaces and returns true' do
        memcache = { manage_tickets: [1, 2], helpdesk_actions: [1] }
        platform_cache = { manage_tickets: [1, 2], helpdesk_actions: [1, 2, 3] }
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be true
        expect(Rails.logger).not_to have_received(:warn)
      end

      it 'ignores helpdesk_actions for privilege_groups and returns true' do
        memcache = { manage_tickets: { 1 => [10] }, helpdesk_actions: { 1 => [20] } }
        platform_cache = { manage_tickets: { 1 => [10] }, helpdesk_actions: { 1 => [99] } }
        result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
        expect(result).to be true
        expect(Rails.logger).not_to have_received(:warn)
      end
    end

    context 'when caches do not match' do
      let(:memcache) { { manage_tickets: [1, 2, 3] } }
      let(:platform_cache) { { manage_tickets: [1, 2, 4] } }

      it 'returns false and logs warnings with cache details' do
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be false
        expect(Rails.logger).to have_received(:warn).with(/privileged_workspaces cache mismatch detected/)
        expect(Rails.logger).to have_received(:warn).with(/Value differences/)
      end

      it 'includes account_id and user_id in the warning message' do
        user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(Rails.logger).to have_received(:warn).with(
          /acc_id: #{user.account_id}, user_id: #{user.id}/
        )
      end
    end

    context 'when comparing privilege_groups type' do
      context 'when caches match' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20],  2 => [30, 40] } } }
        let(:platform_cache) { { manage_tickets: { 1 => [20, 10], 2 => [40, 30] } } }

        it 'returns true and does not log warnings' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
          expect(Rails.logger).not_to have_received(:warn)
        end
      end

      context 'when caches do not match' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20],  2 => [30, 40] } } }
        let(:platform_cache) { { manage_tickets: { 1 => [10, 30], 2 => [20, 40] } } }

        it 'returns false and logs warnings with cache details' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
        end
      end

      context 'when there is a type mismatch (not a Hash)' do
        let(:memcache) { { manage_tickets: [10, 20] } }
        let(:platform_cache) { { manage_tickets: { 1 => [10, 20] } } }

        it 'returns false and logs structural mismatch with type information' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
          expect(Rails.logger).to have_received(:warn).with(/structural_mismatch/)
          expect(Rails.logger).to have_received(:warn).with(/memcache_type.*Array/)
          expect(Rails.logger).to have_received(:warn).with(/platform_type.*Hash/)
        end
      end

      context 'when platform_cache value is not a Hash' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20] } } }
        let(:platform_cache) { { manage_tickets: [10, 20] } }

        it 'returns false and logs structural mismatch' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
          expect(Rails.logger).to have_received(:warn).with(/structural_mismatch/)
        end
      end

      context 'when nested workspace keys do not match' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20], 2 => [30, 40] } } }
        let(:platform_cache) { { manage_tickets: { 1 => [10, 20], 3 => [50, 60] } } }

        it 'returns false and logs workspace key mismatch' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
          expect(Rails.logger).to have_received(:warn).with(/workspace_key_mismatch/)
          expect(Rails.logger).to have_received(:warn).with(/only_in_memcache.*2/)
          expect(Rails.logger).to have_received(:warn).with(/only_in_platform.*3/)
        end
      end

      context 'when memcache has extra workspace keys' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20], 2 => [30, 40], 3 => [50] } } }
        let(:platform_cache) { { manage_tickets: { 1 => [10, 20] } } }

        it 'returns false and logs all missing workspace keys' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
          expect(Rails.logger).to have_received(:warn).with(/workspace_key_mismatch/)
          expect(Rails.logger).to have_received(:warn).with(/only_in_memcache.*2, 3/)
        end
      end

      context 'when platform_cache has extra workspace keys' do
        let(:memcache) { { manage_tickets: { 1 => [10, 20] } } }
        let(:platform_cache) { { manage_tickets: { 1 => [10, 20], 2 => [30, 40], 3 => [50] } } }

        it 'returns false and logs all missing workspace keys' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
          expect(Rails.logger).to have_received(:warn).with(/privilege_groups cache mismatch detected/)
          expect(Rails.logger).to have_received(:warn).with(/workspace_key_mismatch/)
          expect(Rails.logger).to have_received(:warn).with(/only_in_platform.*2, 3/)
        end
      end

      context 'with OpenTelemetry integration' do
        let(:tracer) { double('tracer') }
        let(:tracer_provider) { double('tracer_provider', tracer: tracer) }

        before do
          allow(OpenTelemetry).to receive(:tracer_provider).and_return(tracer_provider)
          allow(tracer).to receive(:in_span)
          allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
        end

        context 'for key mismatches' do
          let(:memcache) { { manage_tickets: [1, 2, 3], view_problems: [1] } }
          let(:platform_cache) { { manage_tickets: [1, 2, 3], view_ci: [1, 2] } }

          it 'creates span with key mismatch details' do
            expect(tracer).to receive(:in_span).with(
              'Custom/Cache/compare_and_log_caches/key_mismatch',
              attributes: hash_including(
                'cache.type' => 'privileged_workspaces',
                'cache.mismatch_type' => 'key_difference',
                'account.id' => user.account_id,
                'user.id' => user.id,
                'cache.only_in_memcache' => 'view_problems',
                'cache.only_in_platform' => 'view_ci'
              )
            )
            user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          end
        end

        context 'for value mismatches' do
          let(:memcache) { { manage_tickets: [1, 2, 3], view_problems: [1, 4] } }
          let(:platform_cache) { { manage_tickets: [1, 2, 4], view_problems: [1, 4] } }

          it 'creates span with value mismatch details' do
            expect(tracer).to receive(:in_span).with(
              'Custom/Cache/compare_and_log_caches/value_mismatch',
              attributes: hash_including(
                'cache.type' => 'privileged_workspaces',
                'cache.mismatch_type' => 'value_difference',
                'account.id' => user.account_id,
                'user.id' => user.id,
                'cache.affected_privileges' => 'manage_tickets',
                'cache.difference_count' => 1
              )
            )
            user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          end
        end

        context 'when OpenTelemetry raises an error' do
          before do
            allow(tracer).to receive(:in_span).and_raise(StandardError.new('OTel error'))
          end

          let(:memcache) { { manage_tickets: [1, 2, 3] } }
          let(:platform_cache) { { manage_tickets: [1, 2, 4] } }

          it 'logs the telemetry error' do
            expect(Rails.logger).to receive(:error).with(/Failed to record cache mismatch span/)
            user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          end

          it 'still returns false for cache mismatch' do
            result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
            expect(result).to be false
          end

          it 'does not break the cache comparison logic' do
            expect { user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces) }.not_to raise_error
          end
        end
      end
    end
  end

  describe '#record_cache_mismatch_span' do
    let(:tracer) { double('tracer') }
    let(:tracer_provider) { double('tracer_provider', tracer: tracer) }

    before do
      allow(OpenTelemetry).to receive(:tracer_provider).and_return(tracer_provider)
      allow(tracer).to receive(:in_span)
      allow(Rails.logger).to receive(:error)
    end

    context 'for key difference' do
      let(:key_diff) do
        {
          only_in_memcache: [:view_problems, :view_changes],
          only_in_platform: [:view_ci]
        }
      end

      it 'creates span with key diff attributes' do
        expect(tracer).to receive(:in_span).with(
          'Custom/Cache/compare_and_log_caches/key_mismatch',
          attributes: {
            'cache.type' => 'privileged_workspaces',
            'cache.mismatch_type' => 'key_difference',
            'account.id' => user.account_id,
            'user.id' => user.id,
            'cache.only_in_memcache' => 'view_problems,view_changes',
            'cache.only_in_platform' => 'view_ci'
          }
        )
        user.send(:record_cache_mismatch_span,
          'Custom/Cache/compare_and_log_caches/key_mismatch',
          type: :privileged_workspaces,
          mismatch_type: 'key_difference',
          key_diff: key_diff
        )
      end
    end

    context 'for value difference' do
      let(:differences) do
        {
          manage_tickets: { only_in_memcache: [3], only_in_platform: [4] },
          view_ci: { only_in_memcache: [1], only_in_platform: [2] }
        }
      end

      it 'creates span with difference attributes' do
        expect(tracer).to receive(:in_span).with(
          'Custom/Cache/compare_and_log_caches/value_mismatch',
          attributes: {
            'cache.type' => 'privilege_groups',
            'cache.mismatch_type' => 'value_difference',
            'account.id' => user.account_id,
            'user.id' => user.id,
            'cache.affected_privileges' => 'manage_tickets,view_ci',
            'cache.difference_count' => 2
          }
        )
        user.send(:record_cache_mismatch_span,
          'Custom/Cache/compare_and_log_caches/value_mismatch',
          type: :privilege_groups,
          mismatch_type: 'value_difference',
          differences: differences
        )
      end
    end

    context 'when OpenTelemetry raises an error' do
      before do
        allow(tracer).to receive(:in_span).and_raise(StandardError.new('OTel failure'))
      end

      it 'logs the error and does not raise' do
        expect(Rails.logger).to receive(:error).with(/Failed to record cache mismatch span: OTel failure/)
        expect do
          user.send(:record_cache_mismatch_span,
            'Custom/Cache/compare_and_log_caches/key_mismatch',
            type: :privileged_workspaces,
            mismatch_type: 'key_difference',
            key_diff: { only_in_memcache: [], only_in_platform: [] }
          )
        end.not_to raise_error
      end
    end
  end

  describe '#should_cache_platform_data?' do
    let(:tracer) { double('tracer') }
    let(:tracer_provider) { double('tracer_provider', tracer: tracer) }

    before do
      allow(OpenTelemetry).to receive(:tracer_provider).and_return(tracer_provider)
      allow(tracer).to receive(:in_span)
    end

    context 'when authz_version is nil' do
      it 'returns false' do
        expect(user.send(:should_cache_platform_data?, nil, 5)).to be false
      end
    end

    context 'when authz_version is negative' do
      it 'returns false' do
        expect(user.send(:should_cache_platform_data?, -1, 5)).to be false
      end
    end

    context 'when authz_version is behind local_version' do
      it 'returns false' do
        expect(user.send(:should_cache_platform_data?, 3, 5)).to be false
      end

      it 'records a version_behind mismatch span' do
        expect(tracer).to receive(:in_span).with(
          'Custom/Cache/version_check/version_mismatch',
          attributes: hash_including(
            'cache.type' => 'version_check',
            'cache.mismatch_type' => 'version_behind'
          )
        )
        user.send(:should_cache_platform_data?, 3, 5)
      end
    end

    context 'when authz_version equals local_version' do
      it 'returns true' do
        expect(user.send(:should_cache_platform_data?, 5, 5)).to be true
      end
    end

    context 'when authz_version is ahead of local_version' do
      it 'returns true' do
        expect(user.send(:should_cache_platform_data?, 10, 5)).to be true
      end
    end
  end

  describe '#record_cache_mismatch_span' do
    let(:tracer) { double('tracer') }
    let(:tracer_provider) { double('tracer_provider', tracer: tracer) }

    before do
      allow(OpenTelemetry).to receive(:tracer_provider).and_return(tracer_provider)
      allow(tracer).to receive(:in_span)
    end

    it 'includes account.id and user.id in attributes' do
      expect(tracer).to receive(:in_span).with(
        'test_span',
        attributes: hash_including(
          'account.id' => user.account_id,
          'user.id' => user.id
        )
      )
      user.send(:record_cache_mismatch_span,
        'test_span',
        type: :privileged_workspaces,
        mismatch_type: 'test'
      )
    end

    it 'includes authz_version and local_version when provided' do
      expect(tracer).to receive(:in_span).with(
        'test_span',
        attributes: hash_including(
          'cache.authz_version' => 10,
          'cache.local_version' => 5,
          'cache.should_cache' => true
        )
      )
      user.send(:record_cache_mismatch_span,
        'test_span',
        type: :privileged_workspaces,
        mismatch_type: 'test',
        authz_version: 10,
        local_version: 5,
        should_cache: true
      )
    end

    it 'omits account.id from attributes when account_id is blank' do
      allow(user).to receive(:account_id).and_return(nil)
      attrs = nil
      allow(tracer).to receive(:in_span) { |_name, attributes:| attrs = attributes }
      user.send(:record_cache_mismatch_span,
        'test_span',
        type: :privileged_workspaces,
        mismatch_type: 'test'
      )
      expect(attrs).not_to have_key('account.id')
      expect(attrs).to include('user.id' => user.id)
    end

    it 'omits user.id from attributes when id is blank' do
      allow(user).to receive(:id).and_return(nil)
      attrs = nil
      allow(tracer).to receive(:in_span) { |_name, attributes:| attrs = attributes }
      user.send(:record_cache_mismatch_span,
        'test_span',
        type: :privileged_workspaces,
        mismatch_type: 'test'
      )
      expect(attrs).not_to have_key('user.id')
      expect(attrs).to include('account.id' => user.account_id)
    end

    it 'includes differences attributes when differences are provided' do
      diffs = { manage_tickets: { only_in_memcache: [3] }, view_ci: { only_in_memcache: [1] } }
      expect(tracer).to receive(:in_span).with(
        'test_span',
        attributes: hash_including(
          'cache.affected_privileges' => 'manage_tickets,view_ci',
          'cache.difference_count' => 2
        )
      )
      user.send(:record_cache_mismatch_span,
        'test_span',
        type: :privileged_workspaces,
        mismatch_type: 'value_difference',
        differences: diffs
      )
    end
  end

  describe '#compare_and_log_caches' do
    before do
      allow(Users::Permissions::VersionManager).to receive(:get_version_for_account).and_return(9)
    end

    context 'when both caches are nil' do
      it 'returns true for matching empty hashes' do
        result = user.compare_and_log_caches(nil, nil, :privileged_workspaces)
        expect(result).to be true
      end
    end

    context 'when one cache is nil' do
      it 'returns false if memcache is nil and platform_cache has data' do
        platform_cache = { manage_tickets: [1, 2] }
        result = user.compare_and_log_caches(nil, platform_cache, :privileged_workspaces)
        expect(result).to be false
      end

      it 'returns false if platform_cache is nil and memcache has data' do
        memcache = { manage_tickets: [1, 2] }
        result = user.compare_and_log_caches(memcache, nil, :privileged_workspaces)
        expect(result).to be false
      end
    end

    context 'when REPORT_PRIVILEGES are present in platform_cache' do
      it 'excludes report privileges from platform_cache before comparison' do
        memcache = { manage_tickets: [1, 2] }
        platform_cache = {
          manage_tickets: [1, 2],
          analytics_manage_tickets: [1],
          analytics_view_tickets: [2]
        }
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be true
      end
    end

    context 'when keys do not match' do
      let(:memcache) { { manage_tickets: [1, 2] } }
      let(:platform_cache) { { view_tickets: [1, 2] } }

      it 'returns false' do
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be false
      end
    end

    context 'when keys match but in different order' do
      let(:memcache) { { view_tickets: [1], manage_tickets: [2] } }
      let(:platform_cache) { { manage_tickets: [2], view_tickets: [1] } }

      it 'returns true for privileged_workspaces type' do
        result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
        expect(result).to be true
      end
    end

    context 'with type :privileged_workspaces' do
      context 'when values match exactly' do
        let(:memcache) { { manage_tickets: [1, 2, 3] } }
        let(:platform_cache) { { manage_tickets: [1, 2, 3] } }

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'when values match but are in different order' do
        let(:memcache) { { manage_tickets: [3, 1, 2] } }
        let(:platform_cache) { { manage_tickets: [1, 2, 3] } }

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'when values match but have duplicates' do
        let(:memcache) { { manage_tickets: [1, 2, 2, 3] } }
        let(:platform_cache) { { manage_tickets: [1, 2, 3, 3] } }

        it 'returns true after removing duplicates' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'when values do not match' do
        let(:memcache) { { manage_tickets: [1, 2, 3] } }
        let(:platform_cache) { { manage_tickets: [1, 2, 4] } }

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be false
        end
      end

      context 'when one value is empty array' do
        let(:memcache) { { manage_tickets: [] } }
        let(:platform_cache) { { manage_tickets: [1] } }

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be false
        end
      end

      context 'when both values are empty arrays' do
        let(:memcache) { { manage_tickets: [] } }
        let(:platform_cache) { { manage_tickets: [] } }

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'with multiple privileges' do
        let(:memcache) do
          {
            manage_tickets: [1, 2, 3],
            view_problems: [1, 4],
            manage_changes: [5, 6]
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: [3, 1, 2],
            view_problems: [4, 1],
            manage_changes: [6, 5]
          }
        end

        it 'returns true when all values match' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'when one of multiple privilege values do not match' do
        let(:memcache) do
          {
            manage_tickets: [1, 2, 3],
            view_problems: [1, 4],
            manage_changes: [5, 6]
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: [1, 2, 3],
            view_problems: [1, 4],
            manage_changes: [5, 7]
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be false
        end
      end
    end

    context 'with type :privilege_groups' do
      context 'when nested hashes match exactly' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20], 2 => [30] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 20], 2 => [30] }
          }
        end

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end

      context 'when nested hash values are in different order' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [20, 10], 2 => [30] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 20], 2 => [30] }
          }
        end

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end

      context 'when nested hash keys are in different order' do
        let(:memcache) do
          {
            manage_tickets: { 2 => [30], 1 => [10, 20] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 20], 2 => [30] }
          }
        end

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end

      context 'when nested hash values have duplicates' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20, 20], 2 => [30] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 10, 20], 2 => [30] }
          }
        end

        it 'returns true after removing duplicates' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end

      context 'when nested hash keys do not match' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 2 => [10, 20] }
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
        end
      end

      context 'when nested hash values do not match' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 30] }
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
        end
      end

      context 'when memcache value is not a hash' do
        let(:memcache) do
          {
            manage_tickets: [10, 20]
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 20] }
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
        end
      end

      context 'when platform_cache value is not a hash' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: [10, 20]
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
        end
      end

      context 'with multiple privileges' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20], 2 => [30] },
            view_problems: { 1 => [40, 50] },
            manage_changes: { 3 => [60] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [20, 10], 2 => [30] },
            view_problems: { 1 => [50, 40] },
            manage_changes: { 3 => [60] }
          }
        end

        it 'returns true when all nested values match' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end

      context 'when one of multiple privilege nested values do not match' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [10, 20] },
            view_problems: { 1 => [40, 50] },
            manage_changes: { 3 => [60] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [10, 20] },
            view_problems: { 1 => [40, 50] },
            manage_changes: { 3 => [70] }
          }
        end

        it 'returns false' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be false
        end
      end

      context 'with empty nested hashes' do
        let(:memcache) do
          {
            manage_tickets: {}
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: {}
          }
        end

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end
    end

    context 'with unsupported type' do
      let(:memcache) { { manage_tickets: [1, 2, 3] } }
      let(:platform_cache) { { manage_tickets: [1, 2, 3] } }

      it 'returns false for unknown type' do
        result = user.compare_and_log_caches(memcache, platform_cache, :unknown_type)
        expect(result).to be false
      end

      it 'returns empty differences for unknown type in compare_and_extract_differences' do
        result = user.send(:compare_and_extract_differences, memcache, platform_cache, :unknown_type)
        expect(result).to eq({})
      end
    end

    context 'edge cases' do
      context 'when both caches are empty hashes' do
        it 'returns true' do
          result = user.compare_and_log_caches({}, {}, :privileged_workspaces)
          expect(result).to be true
        end
      end

      context 'when memcache has extra keys after REPORT_PRIVILEGES exclusion' do
        let(:memcache) do
          {
            manage_tickets: [1, 2],
            view_tickets: [3]
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: [1, 2],
            analytics_manage_tickets: [1]
          }
        end

        it 'returns false when keys do not match after exclusion' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privileged_workspaces)
          expect(result).to be false
        end
      end

      context 'with mixed empty and non-empty values in privilege_groups' do
        let(:memcache) do
          {
            manage_tickets: { 1 => [] },
            view_problems: { 1 => [10] }
          }
        end
        let(:platform_cache) do
          {
            manage_tickets: { 1 => [] },
            view_problems: { 1 => [10] }
          }
        end

        it 'returns true' do
          result = user.compare_and_log_caches(memcache, platform_cache, :privilege_groups)
          expect(result).to be true
        end
      end
    end
  end

  describe '.prefetch_privileged_workspaces_for_users' do
    let(:users) { account.all_users.technicians.limit(3).to_a }
    let(:fake_privilege_data) do
      {
        manage_tickets: [1, 2],
        view_problems: [1],
        helpdesk_actions: [1, 2, 3]
      }
    end

    before do
      # Clear any existing instance variables
      users.each do |u|
        u.remove_instance_variable(:@privileged_workspaces_from_cache) if u.instance_variable_defined?(:@privileged_workspaces_from_cache)
      end
      # Ensure feature flags are disabled by default
      allow(Account.current).to receive(:er_rbac_fid_read_api?).and_return(false)
      allow(Account.current).to receive(:er_rbac_read_shadow_mode?).and_return(false)
    end

    context 'when users array is blank' do
      it 'returns nil for nil input' do
        expect(User.prefetch_privileged_workspaces_for_users(nil)).to be_nil
      end

      it 'returns nil for empty array input' do
        expect(User.prefetch_privileged_workspaces_for_users([])).to be_nil
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns nil' do
        expect(User.prefetch_privileged_workspaces_for_users(users)).to be_nil
      end
    end

    context 'when er_rbac_fid_read_api feature is enabled' do
      before do
        allow(Account.current).to receive(:er_rbac_fid_read_api?).and_return(true)
      end

      it 'returns nil and skips batch prefetch' do
        expect(MemcacheKeys).not_to receive(:get_multi_from_cache)
        expect(User.prefetch_privileged_workspaces_for_users(users)).to be_nil
      end
    end

    context 'when er_rbac_read_shadow_mode feature is enabled' do
      before do
        allow(Account.current).to receive(:er_rbac_read_shadow_mode?).and_return(true)
      end

      it 'returns nil and skips batch prefetch' do
        expect(MemcacheKeys).not_to receive(:get_multi_from_cache)
        expect(User.prefetch_privileged_workspaces_for_users(users)).to be_nil
      end
    end

    context 'when both feature flags are disabled' do
      before do
        allow(Account.current).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(Account.current).to receive(:er_rbac_read_shadow_mode?).and_return(false)
      end

      context 'when all users have cache hits' do
        before do
          # Mock get_multi_from_cache to return all users' data
          # Note: get_multi returns the raw cached value, not the [value, expiry] tuple from set_null
          user_keys_with_data = users.each_with_object({}) do |u, hash|
            key = MemcacheKeys.multi_key(:privileged_workspaces, u.account_id, u.id)
            hash[key] = fake_privilege_data
          end
          allow(MemcacheKeys).to receive(:get_multi_from_cache).and_return(user_keys_with_data)
        end

        it 'sets instance variable on each user with cached value' do
          User.prefetch_privileged_workspaces_for_users(users)
          users.each do |u|
            expect(u.instance_variable_defined?(:@privileged_workspaces_from_cache)).to be true
            expect(u.instance_variable_get(:@privileged_workspaces_from_cache)).to eq(fake_privilege_data)
          end
        end

        it 'calls get_multi_from_cache with correct keys' do
          expected_keys = users.map { |u| MemcacheKeys.multi_key(:privileged_workspaces, u.account_id, u.id) }
          expect(MemcacheKeys).to receive(:get_multi_from_cache).with(expected_keys).and_call_original
          User.prefetch_privileged_workspaces_for_users(users)
        end
      end

      context 'when some users have cache misses' do
        let(:first_user) { users.first }
        let(:other_users) { users[1..] }

        before do
          # Mock get_multi_from_cache to return only first user's data
          first_key = MemcacheKeys.multi_key(:privileged_workspaces, first_user.account_id, first_user.id)
          allow(MemcacheKeys).to receive(:get_multi_from_cache).and_return({
            first_key => fake_privilege_data
          })
        end

        it 'sets instance variable only for users with cache hits' do
          User.prefetch_privileged_workspaces_for_users(users)
          expect(first_user.instance_variable_defined?(:@privileged_workspaces_from_cache)).to be true
          other_users.each do |u|
            expect(u.instance_variable_defined?(:@privileged_workspaces_from_cache)).to be false
          end
        end
      end

      context 'when all users have cache misses' do
        before do
          allow(MemcacheKeys).to receive(:get_multi_from_cache).and_return({})
        end

        it 'does not set instance variable on any user' do
          User.prefetch_privileged_workspaces_for_users(users)
          users.each do |u|
            expect(u.instance_variable_defined?(:@privileged_workspaces_from_cache)).to be false
          end
        end
      end

      context 'when privilege_cache_loggers is enabled' do
        before do
          allow(Account.current).to receive(:privilege_cache_loggers?).and_return(true)
          # Mock partial cache hits
          first_key = MemcacheKeys.multi_key(:privileged_workspaces, users.first.account_id, users.first.id)
          allow(MemcacheKeys).to receive(:get_multi_from_cache).and_return({
            first_key => fake_privilege_data
          })
        end

        it 'logs prefetch statistics' do
          expect(Rails.logger).to receive(:info).with(/prefetch_privileged_workspaces:.*users=#{users.size}.*hits=\d+.*misses=\d+/).at_least(:once)
          User.prefetch_privileged_workspaces_for_users(users)
        end
      end

      context 'when cached value is NullObject' do
        before do
          # Mock get_multi_from_cache to return NullObject for all users
          user_keys_with_data = users.each_with_object({}) do |u, hash|
            key = MemcacheKeys.multi_key(:privileged_workspaces, u.account_id, u.id)
            hash[key] = NullObject.instance
          end
          allow(MemcacheKeys).to receive(:get_multi_from_cache).and_return(user_keys_with_data)
        end

        it 'unsets NullObject to nil on instance variable' do
          User.prefetch_privileged_workspaces_for_users(users)
          users.each do |u|
            expect(u.instance_variable_get(:@privileged_workspaces_from_cache)).to be_nil
          end
        end
      end

      context 'with batching behavior' do
        it 'defines PREFETCH_BATCH_SIZE constant' do
          expect(Cache::Memcache::User::PREFETCH_BATCH_SIZE).to eq(500)
        end

        it 'processes keys in batches for large user lists' do
          # Create mock for batch processing - simulate 3 users processed in one batch
          call_count = 0
          allow(MemcacheKeys).to receive(:get_multi_from_cache) do |keys|
            call_count += 1
            keys.index_with { fake_privilege_data }
          end

          User.prefetch_privileged_workspaces_for_users(users)

          # With 3 users and batch size 500, should be 1 batch call
          expect(call_count).to eq(1)
        end
      end
    end
  end

  describe '#should_update_version_despite_mismatch?' do
    context 'when in shadow mode (er_rbac_read_shadow_mode enabled, er_rbac_fid_read_api disabled)' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)
      end

      it 'returns true to always update version' do
        expect(user.send(:should_update_version_despite_mismatch?)).to be true
      end
    end

    context 'when in full migration mode (er_rbac_fid_read_api enabled)' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
      end

      it 'returns false to skip version update on mismatch' do
        expect(user.send(:should_update_version_despite_mismatch?)).to be false
      end
    end

    context 'when in legacy mode (both flags disabled)' do
      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(false)
      end

      it 'returns true (same as shadow mode)' do
        expect(user.send(:should_update_version_despite_mismatch?)).to be true
      end
    end
  end

  describe 'version update logic during cache comparison' do
    let(:freshid_service) { Users::Permissions::FreshidFetchService }
    let(:version_manager) { Users::Permissions::VersionManager }
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_workspaces_platform, account.id, user.id) }

    before do
      allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([nil, 'cas-token'])
      allow(MemcacheKeys).to receive(:set_with_cas)
      allow(user).to receive(:privileged_workspace_from_memcache).and_return({ manage_tickets: [1, 2, 3] })
    end

    context 'in shadow mode with cache mismatch' do
      let(:platform_data) { { manage_tickets: [1, 2, 4] } }  # Mismatch!
      let(:freshid_result) { { data: platform_data, version: 100 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(99)
      end

      it 'updates version despite mismatch' do
        expect(version_manager).to receive(:update_version_for_account).with(user.account_id, 100)
        user.privileged_workspace_from_platform_cache
      end

      it 'logs version update' do
        allow(version_manager).to receive(:update_version_for_account)
        expect(Rails.logger).to receive(:info).with(/Version updated to 100/)
        user.privileged_workspace_from_platform_cache
      end
    end

    context 'in full migration mode with cache mismatch' do
      let(:platform_data) { { manage_tickets: [1, 2, 4] } }  # Mismatch!
      let(:freshid_result) { { data: platform_data, version: 100 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(99)
      end

      it 'does not update version on mismatch' do
        expect(version_manager).not_to receive(:update_version_for_account)
        user.privileged_workspace_from_platform_cache
      end

      it 'logs version skip warning' do
        expect(Rails.logger).to receive(:warn).with(/Skipping version update due to cache mismatch/)
        user.privileged_workspace_from_platform_cache
      end
    end

    context 'in full migration mode with cache match' do
      let(:platform_data) { { manage_tickets: [1, 2, 3] } }  # Match!
      let(:freshid_result) { { data: platform_data, version: 100 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(99)
      end

      it 'updates version when caches match' do
        expect(version_manager).to receive(:update_version_for_account).with(user.account_id, 100)
        user.privileged_workspace_from_platform_cache
      end

      it 'logs version update' do
        allow(version_manager).to receive(:update_version_for_account)
        expect(Rails.logger).to receive(:info).with(/Version updated to 100/)
        user.privileged_workspace_from_platform_cache
      end
    end

    context 'when AuthZ version is nil (FreshID failure)' do
      let(:freshid_result) { { data: {}, version: nil } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
      end

      it 'does not update version' do
        expect(version_manager).not_to receive(:update_version_for_account)
        user.privileged_workspace_from_platform_cache
      end

      it 'does not perform cache comparison' do
        expect(user).not_to receive(:compare_and_log_caches)
        user.privileged_workspace_from_platform_cache
      end
    end

    context 'for existing accounts on first shadow mode hit' do
      let(:platform_data) { { manage_tickets: [1, 2, 3], view_ci: [1, 2] } }
      let(:freshid_result) { { data: platform_data, version: 100 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(nil)  # No local version yet
      end

      it 'establishes baseline version on first hit' do
        expect(version_manager).to receive(:update_version_for_account).with(user.account_id, 100)
        user.privileged_workspace_from_platform_cache
      end
    end
  end

  describe 'privilege_groups version update logic' do
    let(:freshid_service) { Users::Permissions::FreshidFetchService }
    let(:version_manager) { Users::Permissions::VersionManager }
    let(:memc_key) { MemcacheKeys.multi_key(:privileged_groups_platform, account.id, user.id) }

    before do
      allow(MemcacheKeys).to receive(:get_with_cas).with(memc_key).and_return([nil, 'cas-token'])
      allow(MemcacheKeys).to receive(:set_with_cas)
      allow(user).to receive(:privilege_groups_from_memcache).and_return({ manage_tickets: { 1 => [10, 20] } })
    end

    context 'in shadow mode with structural mismatch' do
      let(:platform_data) { { manage_tickets: [10, 20] } }  # Type mismatch - Array instead of Hash!
      let(:freshid_result) { { data: platform_data, version: 101 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(user.account).to receive(:er_rbac_read_shadow_mode?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(100)
      end

      it 'still updates version despite structural mismatch' do
        expect(version_manager).to receive(:update_version_for_account).with(user.account_id, 101)
        user.privilege_groups_from_platform_cache
      end
    end

    context 'in full migration mode with workspace key mismatch' do
      let(:platform_data) { { manage_tickets: { 2 => [10, 20] } } }  # Workspace 2 instead of 1
      let(:freshid_result) { { data: platform_data, version: 101 } }

      before do
        allow(user.account).to receive(:er_rbac_fid_read_api?).and_return(true)
        allow(freshid_service).to receive(:call).and_return(freshid_result)
        allow(version_manager).to receive(:get_version_for_account).and_return(100)
      end

      it 'does not update version on workspace key mismatch' do
        expect(version_manager).not_to receive(:update_version_for_account)
        user.privilege_groups_from_platform_cache
      end
    end
  end
end
