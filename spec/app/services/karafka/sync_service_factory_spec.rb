# frozen_string_literal: true

RSpec.describe ::Karafka::Approval::SyncServiceFactory do
  describe '.build' do
    let(:model) { { id: 1, name: 'Test Approval' } }
    let(:model_changes) { { name: ['Old Name', 'New Name'] } }
    let(:associations) { { approvable: { id: 1234 } } }

    # Define stubs for each service class
    let(:approval_create_service) { instance_double(Karafka::Approval::ApprovalCreateService) }
    let(:approval_update_service) { instance_double(Karafka::Approval::ApprovalUpdateService) }
    let(:approval_set_create_and_update_service) { instance_double(Karafka::Approval::ApprovalSetCreateAndUpdateService) }

    before do
      allow(Karafka::Approval::ApprovalCreateService).to receive(:new).and_return(approval_create_service)
      allow(Karafka::Approval::ApprovalUpdateService).to receive(:new).and_return(approval_update_service)
      allow(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:new).and_return(approval_set_create_and_update_service)
    end

    context 'when the event is approval_create' do
      it 'returns an instance of ApprovalCreateService' do
        action_epoch = Time.now.to_f
        service = described_class.build(
          event: 'approval_create', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )

        expect(service).to eq(approval_create_service)
        expect(Karafka::Approval::ApprovalCreateService).to have_received(:new).with(
          event: 'approval_create', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )
      end
    end

    context 'when the event is approval_update' do
      it 'returns an instance of ApprovalUpdateService' do
        action_epoch = Time.now.to_f
        service = described_class.build(
          event: 'approval_update', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )

        expect(service).to eq(approval_update_service)
        expect(Karafka::Approval::ApprovalUpdateService).to have_received(:new).with(
          event: 'approval_update', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )
      end
    end

    context 'when the event is approval_set_create' do
      it 'returns an instance of ApprovalSetCreateAndUpdateService' do
        action_epoch = Time.now.to_f
        service = described_class.build(
          event: 'approval_set_create', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )

        expect(service).to eq(approval_set_create_and_update_service)
        expect(Karafka::Approval::ApprovalSetCreateAndUpdateService).to have_received(:new).with(
          event: 'approval_set_create', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )
      end
    end

    context 'when the event is approval_set_update' do
      it 'returns an instance of ApprovalSetCreateAndUpdateService' do
        action_epoch = Time.now.to_f
        service = described_class.build(
          event: 'approval_set_update', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )

        expect(service).to eq(approval_set_create_and_update_service)
        expect(Karafka::Approval::ApprovalSetCreateAndUpdateService).to have_received(:new).with(
          event: 'approval_set_update', model: model, model_changes: model_changes, associations: associations,
          action_epoch: action_epoch
        )
      end
    end

    context 'when the event is unknown' do
      it 'raises an ArgumentError' do
        action_epoch = Time.now.to_f
        expect do
          described_class.build(
            event: 'unknown_event', model: model, model_changes: model_changes, associations: associations,
            action_epoch: action_epoch
          )
        end.to raise_error(ArgumentError, "Unknown event type: unknown_event. Expected one of: #{ApprovalsConsumer::ALLOWED_PAYLOAD_TYPES.join(', ')}")
      end
    end
  end
end
