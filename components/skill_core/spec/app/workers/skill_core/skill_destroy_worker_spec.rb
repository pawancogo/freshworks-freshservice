# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::SkillDestroyWorker, type: :worker do
  setup :activate_authlogic

  let(:worker) { described_class.new }
  let(:account) { @account }
  let(:job_args) { {} }

  before do
    login_admin
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'when destroying skills successfully' do
      it 'calls the SkillDestroy service' do
        expect(SkillCore::Skills::SkillDestroy).to receive(:call)
        worker.perform(job_args)
      end

      it 'does not raise an error' do
        allow(SkillCore::Skills::SkillDestroy).to receive(:call)
        expect { worker.perform(job_args) }.not_to raise_error
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Test error' }

      before do
        allow(SkillCore::Skills::SkillDestroy).to receive(:call).and_raise(StandardError.new(error_message))
      end

      it 'logs the error with account information' do
        expect(Rails.logger).to receive(:error).with(/SkillDestroyWorker failed.*#{account.id}.*#{error_message}/)
        expect { worker.perform(job_args) }.to raise_error(StandardError)
      end

      it 'raises the exception after logging' do
        allow(Rails.logger).to receive(:error)
        expect { worker.perform(job_args) }.to raise_error(StandardError, error_message)
      end
    end
  end
end
