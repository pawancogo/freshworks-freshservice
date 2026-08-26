# frozen_string_literal: true

require 'spec_helper'

# Classification: Medium Importance
# Type: Negative Path
# Scenario: enqueue_delete_reconciliation rescues Sidekiq enqueue failures
# Impact: Field delete path must not raise if reconciliation enqueue fails
RSpec.describe UpdateItilFieldValueSidekiq, type: :worker do
  describe '#enqueue_delete_reconciliation (private)' do
    let(:workspace) { double('Workspace', global_workspace?: false, display_id: 5) }
    let(:form) { double('Form', service_form_id: 'fs-ws-1') }
    let(:ctx) { double('WorkspaceProblemFormContext') }

    before do
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
      allow(Workspace).to receive(:current).and_return(workspace)
    end

    # Classification: Medium Importance
    # Type: Negative Path
    # Scenario: GlobalSidekiqWorker.enqueue raises after building args
    # Impact: Covers rescue branch (worker lines 157–159)
    it 'logs error and does not re-raise when enqueue fails' do
      worker = described_class.new
      allow(worker).to receive(:form_context).with(workspace).and_return(ctx)
      allow(ctx).to receive(:get_form).and_return(form)
      allow(GlobalSidekiqWorker).to receive(:enqueue).and_raise(StandardError, 'queue unavailable')

      expect(Rails.logger).to receive(:error).with(/Failed to enqueue field_delete reconciliation/)
      expect { worker.send(:enqueue_delete_reconciliation, workspace, 42) }.not_to raise_error
    end
  end
end
