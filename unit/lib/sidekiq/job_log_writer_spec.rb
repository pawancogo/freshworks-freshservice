# frozen_string_literal: true
require "#{ROOT}/lib/sidekiq/job_log_writer.rb"

RSpec.describe Sidekiq::JobLogWriter, type: :unit do
  describe '.log_details' do
    let(:msg) { 'Test Message' }
    let(:params) { { job_id: 123 } }
    let(:options) { {custom: 'value'} }
    let(:fake_logger) { class_double('FakeLogger') }
    let(:fake_log_event_class) { class_double('FakeLogEventClass') }
    let(:log_event_double) { instance_double('FakeLogEventInstance', to_log_line: "formatted_log_line") }

    it 'creates a JobLogEvent and log it via FSLogger' do
      expect(fake_log_event_class).to receive(:new)
      .with(msg: msg, params: params, options: options).and_return(log_event_double)

      expect(fake_logger).to receive(:sidekiq_bb).with("formatted_log_line")

      described_class.log_details(msg: msg, params: params, options: options, logger: fake_logger, log_event_class: fake_log_event_class)
    end
  end
end
