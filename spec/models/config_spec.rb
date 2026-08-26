# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Config, type: :model do
  describe '#skip_fid_sync' do
    subject(:skip_fid_sync) { config.skip_fid_sync }

    let(:config) { FactoryBot.build_stubbed(:config) }

    around do |example|
      previous_aloha = RequestStore.store[:aloha_signup]
      example.run
    ensure
      if previous_aloha.nil?
        RequestStore.store.delete(:aloha_signup)
      else
        RequestStore.store[:aloha_signup] = previous_aloha
      end
    end

    context 'when RequestStore.store[:aloha_signup] is true' do
      before { RequestStore.store[:aloha_signup] = true }

      it 'returns true' do
        expect(skip_fid_sync).to be(true)
      end
    end

    context 'when RequestStore.store[:aloha_signup] is false' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'returns false' do
        expect(skip_fid_sync).to be(false)
      end
    end

    context 'when RequestStore.store[:aloha_signup] is nil' do
      before { RequestStore.store[:aloha_signup] = nil }

      it 'returns false' do
        expect(skip_fid_sync).to be(false)
      end
    end
  end
end
