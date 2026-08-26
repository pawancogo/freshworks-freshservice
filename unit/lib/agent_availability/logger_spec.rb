# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/logger"
RSpec.describe AgentAvailability::Logger , type: :unit do
  describe '#error' do
    let(:tag) { 'TEST-TAG' }
    let(:message) { 'An error occurred' }
    let(:exception) { StandardError.new("Something went wrong").tap { |e| e.set_backtrace(["line 1", "line 2"]) } }
    let(:logger) { instance_double('Logger') }

    before do
      allow(logger).to receive(:tagged).and_yield
      allow(logger).to receive(:error)
    end

    it 'logs the exception with the correct tag and message' do
      described_class.error(tag: tag, message: message, exception: exception, logger: logger)

      expect(logger).to have_received(:tagged).with(tag)
      expect(logger).to have_received(:error).with(
        "#{message} - Message: #{exception.message} - Backtrace: #{exception.backtrace.join("\n")}"
      )
    end
  end
end
