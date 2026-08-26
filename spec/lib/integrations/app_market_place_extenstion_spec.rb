# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::InstalledApplication, type: :model do
  describe '#secure_configs' do
    let(:app) { double('Application', name: 'test_app', account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID, application_type: 'normal') }
    let(:installed_app) { described_class.new }
    let(:configs) { { a: 1, b: 2 } }

    before do
      allow(installed_app).to receive(:application).and_return(app)
    end

    it 'adds the __meta key with secure config keys' do
      result = installed_app.send(:secure_configs, configs)
      expect(result[:__meta]).to eq({ secure: ::Marketplace::Constants::SECURE_IPARAMS_CONFIG_KEYS })
      expect(result[:a]).to eq(1)
      expect(result[:b]).to eq(2)
    end
  end
end
