# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::RiskAssessmentEnqueuer, type: :unit do
  let(:updated_at) { Time.current }
  let(:entity) do
    double('Change',
      id: 42,
      updated_at: updated_at
    )
  end

  subject { described_class.new(entity: entity) }

  describe '#call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Enqueues risk assessment worker with correct arguments
    # Impact: Core business functionality - triggers async risk computation
    it 'enqueues RiskAssessmentWorker with change_id, account_id, and enqueued_at' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ::Change::RiskAssessmentWorker,
        {
          change_id: 42,
          account_id: Account.current.id,
          enqueued_at: updated_at.to_f
        }
      )

      subject.call
    end
  end

  describe '#entity' do
    # Classification: Low Importance
    # Type: Happy Path
    # Scenario: Exposes entity via attr_reader
    # Impact: Accessor availability
    it 'exposes the entity passed during initialization' do
      expect(subject.entity).to eq(entity)
    end
  end
end
