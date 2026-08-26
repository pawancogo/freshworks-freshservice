# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Csp::StaticUrls, type: :module do
  describe '#call' do

    context 'when reset_needed? is false' do
      it 'does not call reset_policies' do
        csp_static_urls = Csp::StaticUrls.new
        expect(csp_static_urls).not_to receive(:reset_policies)
        csp_static_urls.call
      end

      it 'initializes @@csp_urls with the correct values' do
        csp_static_urls = Csp::StaticUrls.new.call
        expect(csp_static_urls.keys).to eq(CSP_URLS.keys)
      end
    end

    context 'when reset_needed? is true' do
      it 'calls reset_policies' do
        csp_static_urls = Csp::StaticUrls.new
        BaseRedis.set_key_and_expiry(Itil::RedisKeys::RESET_CSP, true)
        expect(csp_static_urls).to receive(:reset_policies)
        csp_static_urls.call
        BaseRedis.set_expiry(Itil::RedisKeys::RESET_CSP, 1)
      end
    end
  end
end
