# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::ItomSpAsm, type: :unit do
  describe '#execute!' do
    let(:expected_payload) do
      {
        flag: 'itom_sp_asm',
        run_async: false,
        args: {}
      }
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'does not call ErmMigratorService and returns false' do
        expect(::StatusPage::ErmMigratorService).not_to receive(:call)
        expect(described_class.execute!).to be false
      end
    end

    context 'when ErmMigratorService returns true' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_return(true)
      end

      it 'returns true' do
        expect(described_class.execute!).to be true
      end

      it 'calls ErmMigratorService once with correct payload' do
        expect(::StatusPage::ErmMigratorService).to receive(:call).once.with(payload: expected_payload).and_return(true)
        described_class.execute!
      end

      it 'passes payload with correct flag, run_async, and args' do
        expect(::StatusPage::ErmMigratorService).to receive(:call) do |payload:|
          expect(payload[:flag]).to eq('itom_sp_asm')
          expect(payload[:run_async]).to be false
          expect(payload[:args]).to eq({})
        end.and_return(true)
        described_class.execute!
      end
    end

    context 'when ErmMigratorService returns false' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_return(false)
      end

      it 'returns false' do
        expect(described_class.execute!).to be false
      end
    end

    context 'when ErmMigratorService returns nil' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_return(nil)
      end

      it 'returns nil' do
        expect(described_class.execute!).to be_nil
      end
    end

    context 'when ErmMigratorService raises StandardError' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_raise(StandardError, 'Connection refused')
      end

      it 'returns false' do
        expect(described_class.execute!).to be false
      end
    end

    context 'when ErmMigratorService raises a StandardError subclass' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_raise(ArgumentError, 'invalid payload')
      end

      it 'returns false' do
        expect(described_class.execute!).to be false
      end
    end

    context 'when execute! is called with args' do
      before do
        allow(::StatusPage::ErmMigratorService).to receive(:call).and_return(true)
      end

      it 'invokes the service and returns the result' do
        expect(described_class.execute!(args: { foo: 'bar' })).to be true
        expect(::StatusPage::ErmMigratorService).to have_received(:call).with(payload: expected_payload)
      end
    end
  end
end
