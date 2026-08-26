# frozen_string_literal: true
require "#{ROOT}/lib/tagged_log_writer"
RSpec.describe TaggedLogWriter, type: :unit do
  let(:logger) { double("logger") }
  let(:msg) { "Test msg" }
  let(:tag) { "TEST-TAG" }

  describe ".error" do
    it "logs with a tag when tag is provided" do
      expect(logger).to receive(:tagged).with(tag).and_yield
      expect(logger).to receive(:error).with(msg)
      described_class.error(msg: msg, tag: tag, logger: logger)
    end

    it "logs without a tag when tag is not provided" do
      expect(logger).to receive(:error).with(msg)
      described_class.error(msg: msg, logger: logger)
    end
  end

  describe ".info" do
    it "logs with a tag when tag is provided" do
      expect(logger).to receive(:tagged).with(tag).and_yield
      expect(logger).to receive(:info).with(msg)
      described_class.info(msg: msg, tag: tag, logger: logger)
    end

    it "logs without a tag when tag is not provided" do
      expect(logger).to receive(:info).with(msg)
      described_class.info(msg: msg, logger: logger)
    end
  end

  describe ".debug" do
    it "logs with a tag when tag is provided" do
      expect(logger).to receive(:tagged).with(tag).and_yield
      expect(logger).to receive(:debug).with(msg)
      described_class.debug(msg: msg, tag: tag, logger: logger)
    end

    it "logs without a tag when tag is not provided" do
      expect(logger).to receive(:debug).with(msg)
      described_class.debug(msg: msg, logger: logger)
    end
  end

  describe ".warn" do
    it "logs with a tag when tag is provided" do
      expect(logger).to receive(:tagged).with(tag).and_yield
      expect(logger).to receive(:warn).with(msg)
      described_class.warn(msg: msg, tag: tag, logger: logger)
    end

    it "logs without a tag when tag is not provided" do
      expect(logger).to receive(:warn).with(msg)
      described_class.warn(msg: msg, logger: logger)
    end
  end
end
