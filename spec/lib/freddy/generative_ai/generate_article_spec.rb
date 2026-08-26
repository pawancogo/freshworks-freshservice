# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::GenerateArticle do

  describe '#call' do
    context "when calling generate article" do
      it "calls freddy" do
        params = { articles_v2: { topic: "VPN issues", target_lang: "da", context: { ti: 'dummy-324536457', channel_name: 'new_article_1324' } } }
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/article/generate").to_return(body: {request_id: 'dummy-324565'}.to_json, status: 202)
        expect(Freddy::GenerativeAi::GenerateArticle.new(params: params.with_indifferent_access).call).to be_truthy
      end
    end
  end

  describe '#payload' do
    context 'when frontend passed incorrect account domain' do
      it 'replace the account domain with correct domain' do
        params = { articles_v2: { topic: 'VPN issues', target_lang: 'da', context: { ti: 'dummy-324536457', channel_name: 'new_article_1324', account_domain: "dummy.freshservice.com" } } }.with_indifferent_access
        response = Freddy::GenerativeAi::GenerateArticle.new(params: ActionController::Parameters.new(params)).send(:payload)
        expect(response[:context][:account_domain]).to eq(Account.current.full_domain)
      end
    end

    context 'when context includes article_id' do
      it 'preserves article_id for Freddy callback context' do
        params = { articles_v2: { topic: 'VPN issues', target_lang: 'da', context: { ti: 't1', channel_name: 'ch', article_id: 99 } } }.with_indifferent_access
        response = Freddy::GenerativeAi::GenerateArticle.new(params: ActionController::Parameters.new(params)).send(:payload)
        expect(response[:context][:article_id]).to eq(99)
      end
    end
  end

  describe '#success' do
    context 'when freddy generate is successful' do
      it 'returns true' do
        params = { articles_v2: { topic: "VPN issues", target_lang: "da", context: { ti: 'dummy-324536457', channel_name: 'new_article_1324' } } }
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/article/generate").to_return(body: {request_id: 'dummy-324565'}.to_json, status: 202)
        expect(Freddy::GenerativeAi::GenerateArticle.new(params: params.with_indifferent_access).success?).to eq(true)
      end
    end

    context 'when freddy generate api is failed' do
      it 'returns false' do
        params = { articles_v2: { topic: "VPN issues", target_lang: "da", context: { ti: 'dummy-324536457', channel_name: 'new_article_1324' } } }
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/article/generate").to_return(body: {}.to_json, status: 400)
        expect(Freddy::GenerativeAi::GenerateArticle.new(params: params.with_indifferent_access).success?).to eq(false)
      end
    end
  end

  describe '#body' do
    it 'returns request_id' do
      response_body = {request_id: 'dummy_123243'}
      params = { articles_v2: { topic: "VPN issues", target_lang: "da", context: { ti: 'dummy-324536457', channel_name: 'new_article_1324' } } }
      allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', body: response_body))
      expect(Freddy::GenerativeAi::GenerateArticle.new(params: params.with_indifferent_access).body).to eq(response_body)
    end
  end
end
