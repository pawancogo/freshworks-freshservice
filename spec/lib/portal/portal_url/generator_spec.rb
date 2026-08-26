# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::PortalUrl::Generator, type: :unit do
  let(:account) { Account.current }
  let(:portal) { double('Portal', portal_name: 'Test Portal 123') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:full_domain).and_return('test')
    allow(account).to receive(:id).and_return(1)
    allow(account).to receive(:domain).and_return('test')
  end

  describe '#call' do
    it 'returns nil when sanitized name is blank' do
      allow(portal).to receive(:portal_name).and_return('   ')
      generator = described_class.new(portal)
      expect(generator.call).to be_nil
    end

    it 'returns generated portal url when DomainGenerator validates' do
      allow(portal).to receive(:portal_name).and_return('My Portal')
      allow(AppConfig).to receive(:[]).with('base_domain').and_return({ Rails.env => 'freshdesk.com' })
      allow(DomainGenerator).to receive(:valid_portal_url?).and_return(true)
      generator = described_class.new(portal)
      expect(generator.call).to match(/\Amyportal.*\.freshdesk\.com\z/)
    end

    it 'retries with random suffix when first attempt is invalid' do
      allow(portal).to receive(:portal_name).and_return('Portal')
      allow(AppConfig).to receive(:[]).with('base_domain').and_return({ Rails.env => 'freshdesk.com' })
      call_count = 0
      allow(DomainGenerator).to receive(:valid_portal_url?) do
        call_count += 1
        call_count >= 2
      end
      generator = described_class.new(portal)
      result = generator.call
      expect(result).to be_present
      expect(DomainGenerator).to have_received(:valid_portal_url?).at_least(:twice)
    end

    it 'returns nil when all attempts fail' do
      allow(portal).to receive(:portal_name).and_return('X')
      allow(AppConfig).to receive(:[]).with('base_domain').and_return({ Rails.env => 'freshdesk.com' })
      allow(DomainGenerator).to receive(:valid_portal_url?).and_return(false)
      generator = described_class.new(portal)
      expect(generator.call).to be_nil
    end
  end
end
