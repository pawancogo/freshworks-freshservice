# frozen_string_literal: true

RSpec.describe Cache::Memcache::WorkspaceForm do
  let(:account) { Account.current }
  let(:workspace_form) { instance_double('WorkspaceForm') }
  let(:cache_key) { "v1/WORKSPACE_FORM:#{account.id}" }

  before do
    allow(account).to receive(:workspace_form).and_return(workspace_form)
    allow(workspace_form).to receive(:include_fields).and_return(workspace_form)
  end

  describe '#workspace_form_from_cache' do
    it 'fetches workspace form from cache' do
      expect(MemcacheKeys).to receive(:fetch).with(cache_key).and_return(workspace_form)
      expect(Rails.logger).to receive(:info).with("WorkspaceForm:: Populating cache account: #{account.id}")

      result = account.workspace_form_from_cache

      expect(result).to eq(workspace_form)
    end

    it 'memoizes the result' do
      expect(MemcacheKeys).to receive(:fetch).once.with(cache_key).and_return(workspace_form)

      # Call the method twice
      account.workspace_form_from_cache
      account.workspace_form_from_cache
    end

    it 'reports errors to NewRelic' do
      error = StandardError.new('Cache error')
      expect(MemcacheKeys).to receive(:fetch).and_raise(error)
      expect(NewRelic::Agent).to receive(:notice_error).with(error.inspect)
      expect(Rails.logger).to receive(:info).with("WorkspaceForm:: Populating cache account: #{account.id}")

      account.workspace_form_from_cache
    end
  end

  describe '#clear_workspace_form_from_cache' do
    it 'clears the workspace form cache' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      expect(Rails.logger).to receive(:info).with("WorkspaceForm:: cache cleared for account: #{account.id}")

      account.clear_workspace_form_from_cache
    end

    it 'removes the memoized instance variable if defined' do
      # Set the memoized value first
      account.instance_variable_set(:@workspace_form_from_cache, workspace_form)
      expect(account.instance_variable_defined?(:@workspace_form_from_cache)).to be true

      account.clear_workspace_form_from_cache

      expect(account.instance_variable_defined?(:@workspace_form_from_cache)).to be false
    end

    it 'does not raise error when memoized variable is not defined' do
      expect { account.clear_workspace_form_from_cache }.not_to raise_error
    end
  end
end
