# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Csp::DirectiveUrls, type: :model do
  let(:directive_name) { 'prefetch_src' }
  let(:mock_csp_config) { { 'prefetch-src' => ['https://example.com'] } }

  before do
    @account.make_current
    stub_const('::CSP_URLS', mock_csp_config)
    allow(BaseRedis).to receive(:get_full_hash).and_return({'prefetch-src' => 'https://prefetch.example.com'})
    allow(BaseRedis).to receive(:add_to_hash)
  end

  describe '#urls' do
    it 'returns the combined CSP config and pod-level URLs' do
      directive_urls_instance = Csp::DirectiveUrls.new(directive: 'prefetch-src')
      expect(directive_urls_instance.urls).to eq("https://example.com https://prefetch.example.com")
    end
  end

  describe '#add_account_level_url' do
    it 'adds the account-level URL to the Redis hash' do
      directive_urls_instance = Csp::DirectiveUrls.new(directive: 'prefetch-src', urls: 'https://account.example.com')
      account_level_urls = directive_urls_instance.safe_send(:account_level_urls)['prefetch-src']
      expect(BaseRedis).to receive(:add_to_hash).with(
        Itil::RedisKeys::ACCOUNT_SPECIFIC_CSP_URLS % { account_id: 1 },
        'prefetch-src',
        "#{account_level_urls} https://account.example.com"
      )
      directive_urls_instance.add_account_level_url
    end
  end

  describe '#pod_level_urls' do
    it 'returns pod level URLs from BaseRedis' do
      directive_urls_instance = Csp::DirectiveUrls.new(directive: 'prefetch-src')
      allow(BaseRedis).to receive(:get_full_hash).and_return({'prefetch-src' => 'https://pod.example.com'})
      expect(directive_urls_instance.send(:pod_level_urls)).to eq({'prefetch-src' => 'https://pod.example.com'})
    end
  end

  describe '#csp_config' do
    it 'combines directive URLs with CSP_CONFIG values' do
      directive_urls_instance = Csp::DirectiveUrls.new(directive: 'prefetch-src')
      allow(directive_urls_instance).to receive(:directive_urls).and_return('prefetch-src')
      expect(directive_urls_instance.send(:csp_config)).to eq("prefetch-src https://example.com")
    end
  end

  describe '#directive_urls' do
    context 'when directive is img-src' do
      it 'returns img-src csp urls' do
        allow(@account).to receive(:organisation_domain).and_return("https://sample.com")
        directive_urls_instance = Csp::DirectiveUrls.new(directive: 'img-src')
        expect(directive_urls_instance.safe_send(:directive_urls)).to eq("https://sample.com")
      end
    end

    context 'when directive is connect-src' do
      it 'returns connect-src csp urls' do
        directive_urls_instance = Csp::DirectiveUrls.new(directive: 'connect-src')
        expect(directive_urls_instance.safe_send(:directive_urls)).to eq("https://central-staging.freshworksapi.com")
      end
    end

    context 'when directive is frame-src' do
      it 'returns frame-src csp urls' do
        allow(@account).to receive(:organisation_domain).and_return("https://sample.com")
        directive_urls_instance = Csp::DirectiveUrls.new(directive: 'frame-src')
        expect(directive_urls_instance.safe_send(:directive_urls)).to include("https://sample.com")
      end
    end
  end
end
