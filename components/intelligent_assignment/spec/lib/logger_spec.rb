# frozen_string_literal: true
require 'spec_helper'

RSpec.describe IntelligentAssignment::Logger, type: :integration do
  describe '.log_error' do
    let(:exception) { StandardError.new("Something went wrong") }
    let(:backtrace) { ["line 1", "line 2"] }

    before do
      exception.set_backtrace(backtrace)
    end

    it 'notifies NewRelic and logs with Rails.logger' do
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(Rails.logger).to receive(:tagged).and_yield
      allow(Rails.logger).to receive(:error)

      described_class.log_error(
        exception: exception,
        tag: 'ROUTE-IQ',
        description: 'Route-Iq service error for',
        current_account_id: 123
      )

      expect(NewRelic::Agent).to have_received(:notice_error).with(
        exception,
        hash_including(description: "Route-Iq service error for 123")
      )

      expect(Rails.logger).to have_received(:error).with(
        "Route-Iq service error for - 123 Something went wrong line 1\nline 2"
      )
    end
  end
end
