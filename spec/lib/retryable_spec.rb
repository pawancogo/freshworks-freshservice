# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Retryable do
  context 'retry' do
    it 'should not retry more than 3 times in case of error and throw error when retries exhausted' do
      count = 0
      expect do
        described_class.execute(max_attempts: 3, error_classes: [ActiveRecord::RecordNotUnique], error_log_params: nil) do
          count += 1
          raise ActiveRecord::RecordNotUnique.new("Record not unique")
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(count).to be(4)
    end

    it 'should not retry more than max attempts and print with error_params if passed' do
      count = 0
      error_params = { test: "this is to test"}
      expect(Rails.logger).to receive(:error) do |log_message|
        expect(log_message).to include(error_params.to_s)
      end.at_least(4).times
      expect do
        described_class.execute(max_attempts: 3, error_classes: [ActiveRecord::RecordNotUnique], error_log_params: error_params) do
          count += 1
          raise ActiveRecord::RecordNotUnique.new("Record not unique")
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(count).to be(4)
    end

    it 'should not retry for other types of errors' do
      count = 0
      expect do
        described_class.execute(max_attempts: 3, error_classes: [ActiveRecord::RecordNotUnique], error_log_params: {}) do
          count += 1
          raise ActiveRecord::RecordNotFound.new("Record not found")
        end
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(count).to be(1)
    end

    it 'should retry for all types of errors if no error classes passed' do
      count = 0
      klass = [ActiveRecord::RecordNotFound, ActiveRecord::RecordNotUnique, Exception]
      expect do
        described_class.execute(max_attempts: 3, error_log_params: {}) do
          count += 1
          raise klass[count - 1].new("Record not found")
        end
      end.to raise_error
      expect(count).to be(4)
    end
  end
end
