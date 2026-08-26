# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/helpdesk/initializers/prometheus', type: :unit do
  describe 'EnvHelper.skip_prometheus?' do
    it 'is documented as skipping in development' do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('development'))
      expect(EnvHelper.skip_prometheus?).to eq(true)
    end

    it 'is documented as skipping when CI is set in test' do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('test'))
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with('CI').and_return('true')
      expect(EnvHelper.skip_prometheus?).to eq(true)
    end

    it 'is documented as skipping when SKIP_PROM_EXPORT is set' do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with('SKIP_PROM_EXPORT').and_return('1')
      # EnvHelper returns ENV['SKIP_PROM_EXPORT'] verbatim (truthy string), not boolean true.
      expect(EnvHelper.skip_prometheus?).to be_truthy
    end
  end

  describe 'middleware and client (depends on boot-time EnvHelper.skip_prometheus?)' do
    context 'when prometheus is not skipped' do
      before { skip 'prometheus is skipped in this process (dev/CI/SKIP_PROM_EXPORT)' if EnvHelper.skip_prometheus? }

      it 'inserts PrometheusExporter::Middleware into the stack' do
        klasses = Rails.application.middleware.map(&:klass)
        expect(klasses).to include(PrometheusExporter::Middleware)
      end

      it 'defines a PrometheusExporter::Client as $prom_client' do
        expect(defined?($prom_client)).to eq('global-variable')
        expect($prom_client).to be_a(PrometheusExporter::Client)
      end
    end
  end
end
