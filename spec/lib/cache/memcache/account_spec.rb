# frozen_string_literal: true

RSpec.describe Cache::Memcache::Account do
  include GroupHelper

  let(:account) { Account.current }

  context 'agents_from_cache' do
    it 'should return agents from cache' do
      expected =
        Account.current.workspaces.visible_include_global.includes(:workspace_logo).map do |ws|
          [ws.display_id, ws.agents_from_cache.map(&:user_id)]
        end.to_h

      expect(account.ws_agents_map_from_cache).to eq(expected)
    end

    it 'should invalidate agents from cache' do
      account.ws_agents_map_from_cache
      account.instance_variable_get('@ws_agents_map_from_cache').should_not be_nil
      account.workspaces.each { |workspace| workspace.clear_workspace_agents_from_cache }
      account.instance_variable_get('@ws_agents_map_from_cache').should be_nil
    end
  end

  context 'restricted_group_ids_from_cache' do
    let(:primary_workspace) { Workspace.primary_workspace }

    before do
      account.clear_restricted_group_ids_from_cache
    end

    it 'should return restricted group ids from cache' do
      restricted_group1 = create_group(account, name: "Restricted1_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
      restricted_group2 = create_group(account, name: "Restricted2_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
      non_restricted_group = create_group(account, name: "NonRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

      result = account.restricted_group_ids_from_cache

      expect(result).to include(restricted_group1.id)
      expect(result).to include(restricted_group2.id)
      expect(result).not_to include(non_restricted_group.id)
    end

    it 'should return empty array when no restricted groups exist' do
      create_group(account, name: "NonRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

      result = account.restricted_group_ids_from_cache

      expect(result).to be_empty
    end

    it 'should memoize the result in instance variable' do
      create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      account.restricted_group_ids_from_cache

      expect(account.instance_variable_get(:@restricted_group_ids_from_cache)).not_to be_nil
    end

    it 'should use memoization for subsequent calls' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # First call populates cache
      first_result = account.restricted_group_ids_from_cache

      # Subsequent calls should use memoized value (same object_id)
      second_result = account.restricted_group_ids_from_cache

      expect(first_result).to eq(second_result)
      expect(first_result.object_id).to eq(second_result.object_id)
      expect(first_result).to include(restricted_group.id)
    end

    it 'should use memcache when instance variable is cleared' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # First call populates both instance variable and memcache
      first_result = account.restricted_group_ids_from_cache

      # Clear only instance variable, memcache should still have the value
      account.remove_instance_variable(:@restricted_group_ids_from_cache)

      # Second call should return same data (fetched from memcache)
      second_result = account.restricted_group_ids_from_cache

      expect(second_result).to eq(first_result)
      expect(second_result).to include(restricted_group.id)
    end
  end

  context 'clear_restricted_group_ids_from_cache' do
    let(:primary_workspace) { Workspace.primary_workspace }

    it 'should clear the memcache key' do
      create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Populate cache
      account.restricted_group_ids_from_cache

      # Clear cache
      account.clear_restricted_group_ids_from_cache

      # Instance variable should be cleared
      expect(account.instance_variable_defined?(:@restricted_group_ids_from_cache)).to be false
    end

    it 'should force refetch from DB after clearing' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Populate cache
      account.restricted_group_ids_from_cache

      # Clear cache
      account.clear_restricted_group_ids_from_cache

      # Create new restricted group
      new_restricted_group = create_group(account, name: "NewRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Should include new group after refetch
      result = account.restricted_group_ids_from_cache

      expect(result).to include(restricted_group.id)
      expect(result).to include(new_restricted_group.id)
    end
  end

  context '#formserv_module_configuration_from_cache' do
    let(:module_name) { 'Itil::ProblemField' }
    let(:config) { double('FormservModuleConfiguration') }

    before do
      account.instance_variable_set(:@formserv_module_configuration_cache, nil)
      allow(MemcacheKeys).to receive(:multi_key)
        .with(:formserv_module_configuration, account.id, module_name)
        .and_return("formserv_module_configuration_#{account.id}_#{module_name}")
      allow(MemcacheKeys).to receive(:fetch).and_yield
      allow(FormservModuleConfiguration).to receive(:find_by)
        .with(module_name: module_name, account_id: account.id)
        .and_return(config)
    end

    it 'returns the configuration for the given module_name' do
      result = account.formserv_module_configuration_from_cache(module_name)
      expect(result).to eq(config)
    end

    it 'memoizes the result in @formserv_module_configuration_cache' do
      account.formserv_module_configuration_from_cache(module_name)
      cache = account.instance_variable_get(:@formserv_module_configuration_cache)
      expect(cache).to be_a(Hash)
      expect(cache[module_name]).to eq(config)
    end

    it 'returns the same memoized object on subsequent calls' do
      first_result = account.formserv_module_configuration_from_cache(module_name)
      second_result = account.formserv_module_configuration_from_cache(module_name)
      expect(first_result.object_id).to eq(second_result.object_id)
    end

    it 'does not query the DB again on subsequent calls' do
      account.formserv_module_configuration_from_cache(module_name)
      expect(FormservModuleConfiguration).not_to receive(:find_by)
      account.formserv_module_configuration_from_cache(module_name)
    end

    it 'caches different module names independently' do
      other_module = 'Itil::ChangeField'
      other_config = double('OtherConfig')
      allow(MemcacheKeys).to receive(:multi_key)
        .with(:formserv_module_configuration, account.id, other_module)
        .and_return("formserv_module_configuration_#{account.id}_#{other_module}")
      allow(FormservModuleConfiguration).to receive(:find_by)
        .with(module_name: other_module, account_id: account.id)
        .and_return(other_config)

      result1 = account.formserv_module_configuration_from_cache(module_name)
      result2 = account.formserv_module_configuration_from_cache(other_module)

      expect(result1).to eq(config)
      expect(result2).to eq(other_config)
    end

    it 'returns nil when no configuration exists' do
      allow(FormservModuleConfiguration).to receive(:find_by)
        .with(module_name: module_name, account_id: account.id)
        .and_return(nil)

      result = account.formserv_module_configuration_from_cache(module_name)
      expect(result).to be_nil
    end

    it 'uses the correct memcache key' do
      expect(MemcacheKeys).to receive(:multi_key)
        .with(:formserv_module_configuration, account.id, module_name)
      expect(MemcacheKeys).to receive(:fetch).and_yield
      account.formserv_module_configuration_from_cache(module_name)
    end
  end

  context '#clear_formserv_module_configuration_from_cache' do
    let(:module_name) { 'Itil::ProblemField' }
    let(:config) { double('FormservModuleConfiguration') }
    let(:cache_key) { "formserv_module_configuration_#{account.id}_#{module_name}" }

    before do
      account.instance_variable_set(:@formserv_module_configuration_cache, { module_name => config })
      allow(MemcacheKeys).to receive(:multi_key)
        .with(:formserv_module_configuration, account.id, module_name)
        .and_return(cache_key)
      allow(MemcacheKeys).to receive(:delete_from_cache)
    end

    it 'deletes the memcache key' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      account.clear_formserv_module_configuration_from_cache(module_name)
    end

    it 'resets the entire memoized cache hash to nil' do
      account.clear_formserv_module_configuration_from_cache(module_name)
      expect(account.instance_variable_get(:@formserv_module_configuration_cache)).to be_nil
    end

    it 'forces a refetch on the next call' do
      account.clear_formserv_module_configuration_from_cache(module_name)

      new_config = double('NewConfig')
      allow(MemcacheKeys).to receive(:fetch).and_yield
      allow(FormservModuleConfiguration).to receive(:find_by)
        .with(module_name: module_name, account_id: account.id)
        .and_return(new_config)

      result = account.formserv_module_configuration_from_cache(module_name)
      expect(result).to eq(new_config)
    end
  end

  context '#find_skill_by_intent_and_entities' do
    let(:intent) { 'issue' }
    let(:entities) { 'macbook, window' }
    let(:skill) { double('Skill', id: 42) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account.skills).to receive(:find_by).with(intent: intent, entities: entities).and_return(skill)
      allow(MemcacheKeys).to receive(:fetch).and_yield
    end

    it 'returns the skill id if found' do
      expect(account.find_skill_by_intent_and_entities(intent, entities)).to eq(42)
    end

    it 'returns nil if skill is not found' do
      allow(account.skills).to receive(:find_by).with(intent: intent, entities: entities).and_return(nil)
      expect(account.find_skill_by_intent_and_entities(intent, entities)).to be_nil
    end

    it 'uses the correct cache key' do
      expect(MemcacheKeys).to receive(:fetch).with(/SKILL_ID/).and_yield
      account.find_skill_by_intent_and_entities(intent, entities)
    end
  end

  context '#ham_enabled? #sam_enabled? #itam_enabled?' do
    context 'when itam_powered_from_device42? is false' do
      before { allow(account).to receive(:itam_powered_from_device42?).and_return(false) }

      it 'ham_enabled? delegates to features_included?(:cmdb)' do
        allow(account).to receive(:features_included?).with(:cmdb).and_return(true)
        expect(account.ham_enabled?).to be true
      end

      it 'sam_enabled? delegates to features_included?(:cmdb)' do
        allow(account).to receive(:features_included?).with(:cmdb).and_return(false)
        expect(account.sam_enabled?).to be false
      end

      it 'itam_enabled? delegates to features_included?(:cmdb)' do
        allow(account).to receive(:features_included?).with(:cmdb).and_return(true)
        expect(account.itam_enabled?).to be true
      end
    end

    context 'when itam_powered_from_device42? is true' do
      before { allow(account).to receive(:itam_powered_from_device42?).and_return(true) }

      it 'ham_enabled? uses hardware_asset_management' do
        allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        expect(account.ham_enabled?).to be true
      end

      it 'sam_enabled? uses software_asset_management' do
        allow(account).to receive(:features_included?).with(:software_asset_management).and_return(false)
        expect(account.sam_enabled?).to be false
      end

      it 'itam_enabled? returns true when hardware_asset_management is enabled' do
        allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        allow(account).to receive(:features_included?).with(:software_asset_management).and_return(false)
        expect(account.itam_enabled?).to be true
      end

      it 'itam_enabled? returns false when neither hardware nor software asset management is enabled' do
        allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
        allow(account).to receive(:features_included?).with(:software_asset_management).and_return(false)
        expect(account.itam_enabled?).to be false
      end
    end
  end
end
