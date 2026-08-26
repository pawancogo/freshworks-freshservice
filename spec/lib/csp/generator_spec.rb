# frozen_string_literal: true

require 'rails_helper'
RSpec.describe Csp::Generator, type: :module do
  let(:request) { instance_double(ActionDispatch::Request, cookies: { "_itildesk_session" => "cookie_value" }) }

  before do
    @account.make_current
  end

  describe '#csp_urls' do
    it 'generates CSP URLs' do
      csp_urls = Csp::Generator.new.csp_urls
      expect(csp_urls.class).to eq(String)
      expect(csp_urls).not_to be_nil
    end

    it 'size should not exceed 8KB' do
      csp_urls = Csp::Generator.new.csp_urls
      expect(csp_urls.bytesize).to be <= 8192
    end
  end

  describe '#account_level_urls' do
    it 'retrieves account-specific URLs from Redis' do
      csp_urls = {'directive1' => 'account_url1', 'directive2' => 'account_url2'}
      allow(BaseRedis).to receive(:get_full_hash).and_return(csp_urls)
      expect(BaseRedis).to receive(:get_full_hash).with(Itil::RedisKeys::ACCOUNT_SPECIFIC_CSP_URLS % { account_id: @account.id })
      csp_policy_manager = Csp::Generator.new
      expect(csp_policy_manager.account_level_urls).to eq(csp_urls)
    end
  end

  describe '#csp_report_only_mode?' do
    context 'when CSP is enabled and report only mode is true and it is a web request' do
      it 'returns true' do
        BaseRedis.sadd(Redis::RedisKeys::CONTENT_SECURITY_POLICY, @account.id)
        BaseRedis.set_key(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY, true)
        csp_policy_manager = Csp::Generator.new(request: request)
        expect(csp_policy_manager.csp_report_only_mode?).to be true
      end
    end

    context 'when any condition for report-only mode is false' do
      it 'returns false' do
        BaseRedis.set_key(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY, false)
        csp_policy_manager = Csp::Generator.new(request: request)
        expect(csp_policy_manager.csp_report_only_mode?).to be false
      end
    end
  end
end
