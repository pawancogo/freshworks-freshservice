# frozen_string_literal: true
require "#{ROOT}/lib/sidekiq/job_log_event.rb"

RSpec.describe Sidekiq::JobLogEvent, type: :unit do
  let(:msg) do
    {
      'class' => 'HardWorker',
      'queue' => 'default',
      'args' => [{ klass: 'HardWorker' }],
      'account_id' => 123,
      'response_time' => 2.5,
      'jid' => 'abc123',
      'uuid' => 'uuid-456',
      'created_at' => 1_000.0,
      'start_time' => 1_002.5,
      'sz' => 200
    }
  end

  let(:params) do
    { account_id: 456 }
  end

  let(:options) do
    { status: 200, job_tag: 'tag1' }
  end

  subject { described_class.new(msg: msg, params: params, options: options) }

  describe "#to_log_line" do
    it "returns the correct log line" do
      expected_log_line = [
        "wkr=HardWorker",
        "q=default",
        "sq=default",
        "a=123",
        "r=2.5",
        "j=abc123",
        "uid=uuid-456",
        "et=#{Time.at(1_000.0)}", # rubocop:disable Cop/CopDisableFinder, Rails/TimeZone
        "pt=1002.5", # rubocop:enable Cop/CopDisableFinder, Rails/TimeZone
        "st=200",
        "sz=200",
        "wt=2.5", # (start_time - created_at) = 1002.5 - 1000.0 = 2.5
        "drn=5.0", # response_time + queue_wait_time = 2.5 + 2.5
        "jt=tag1"
      ].join(",")

      expect(subject.to_log_line).to eq(expected_log_line)
    end
  end

  describe "#queue_wait_time" do
    it "calculates the queue wait time correctly" do
      expect(subject.send(:queue_wait_time)).to eq(2.5)
    end
  end

  describe "#total_service_time" do
    it "calculates the total service time correctly" do
      expect(subject.send(:total_service_time)).to eq(5.0)
    end
  end

  describe "#rounded" do
    it "rounds the value to 2 decimals" do
      expect(subject.send(:rounded, 2.5678)).to eq(2.57)
    end
  end

  describe "#payload_size" do
    it "calculates params size if msg[:sz] is not present" do
      subject.msg['sz'] = nil
      expect(subject.send(:payload_size)).to eq(17)
    end

    it "calculates params nil scenarios if msg[:sz] is not present" do
      subject.msg['sz'] = nil
      subject.instance_variable_set(:@params, nil)
      expect(subject.send(:payload_size)).to eq(0)
    end
  end
end
