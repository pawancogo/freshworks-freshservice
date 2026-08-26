# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::RiskAssessmentWorker, type: :model do
  let(:account) { double('Account', id: 1) }
  let(:changes_scope) { double('ChangesScope') }
  let(:change) { double('Change', id: 100, closed?: false, deleted?: false) }
  let(:service) { double('RiskAssessmentService') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:itil_changes).and_return(changes_scope)
  end

  describe '#perform' do
    context 'when change exists' do
      before do
        allow(changes_scope).to receive(:find_by).with(id: 100).and_return(change)
      end

      it 'calls RiskAssessmentService with the change' do
        expect(Change::RiskAssessmentService).to receive(:new).with(change, enqueued_at: nil).and_return(service)
        expect(service).to receive(:call)

        subject.perform({ 'change_id' => 100 })
      end
    end

    context 'when change does not exist' do
      before do
        allow(changes_scope).to receive(:find_by).with(id: 100).and_return(nil)
      end

      it 'returns early without calling service' do
        expect(Change::RiskAssessmentService).not_to receive(:new)

        subject.perform({ 'change_id' => 100 })
      end
    end

    context 'when service raises an error' do
      before do
        allow(changes_scope).to receive(:find_by).with(id: 100).and_return(change)
        allow(Change::RiskAssessmentService).to receive(:new).and_return(service)
        allow(service).to receive(:call).and_raise(StandardError, 'something broke')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and re-raises' do
        expect(Rails.logger).to receive(:error).with(/RiskAssessmentWorker.*something broke/)

        expect do
          subject.perform({ 'change_id' => 100 })
        end.to raise_error(StandardError, 'something broke')
      end
    end
  end
end
