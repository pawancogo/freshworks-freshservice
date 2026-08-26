# frozen_string_literal: true
require 'spec_helper'

describe Cache::InstanceManagement::ConfigurationCacheStore do
  before_all do
    # @account = Account.current
    # @account.workspaces.first.make_current
    # WorkspacePrivilege.all.delete_all
    @module_handler = Object.new.extend(Cache::InstanceManagement::ConfigurationCacheStore)
  end

  context 'fetch_configuration' do
    it 'should return nil if empty string is returned from the cache' do
      allow(BaseRedis).to(receive(:get_value_from_hash_key)).and_return('')
      allow(@module_handler).to(receive(:im_configs_cache_key)).and_return('')
      allow(@module_handler).to(receive(:field_name)).and_return('')
      expect(@module_handler.safe_send(:fetch_configuration, '', '')).to be_nil
    end
  end
end
