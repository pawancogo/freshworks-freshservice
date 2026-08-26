# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationCreateService, type: :service do
  include CommunicationHelper
  include CommunicationChannelHelper
  include HelpdeskExceptions

  let(:object_record) { account.tickets.first }
  let(:sender) { account.technicians.active(true).first }
  let(:params) { communication_params(object_record, sender) }

  describe '#call' do
    context 'when validation fails' do
      it 'returns an error response' do
        params[:sender_id] = 'invalid-type'
        response = described_class.new(params: params).call
        expect(response.success).to be_falsey
        expect(response.item.errors).to be_present
        expect(response.item.errors).to be_of_kind(:sender_id, :datatype_mismatch)
      end
    end

    context 'when validation passes' do
      before do
        allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
      end

      context 'when object record is not found' do
        it 'returns an error response' do
          params[:object_id] = Faker::Number.number(digits: 5).to_i
          response = described_class.new(params: params).call
          expect(response.success).to be_falsey
          expect(response.item.errors).to be_present
          expect(response.item.errors[:object_record]).to include("ticket with id #{params[:object_id]} not found")
        end
      end

      context 'when no of communications exceed the allowed limit' do
        it 'returns an error response' do
          FactoryBot.create_list(:communication, Communication::Constants::MAX_COMMUNICATIONS_COUNT, account: account, object_id: params[:object_id])
          response = described_class.new(params: params).call

          expect(response.success).to be_falsey
          expect(response.item.errors).to be_present
          expect(response.item.errors[:object_record]).to include("You have reached the maximum limit of sending #{Communication::Constants::MAX_COMMUNICATIONS_COUNT} emails per #{params[:object_type].singularize}.")
        end
      end

      context 'when communication and channels are successfully created' do
        before { allow(CloudAdapter::Storage).to receive(:store).and_return(nil) }
        it 'returns a success response' do
          response = described_class.new(params: params).call
          expect(response.success).to be_truthy
          expect(response.item.persisted?).to be_truthy
        end

        it 'creates a new communication and communication channel' do
          expect {  described_class.new(params: params).call }.to change(Communication::CommunicationMessage, :count).by(1)
            .and change(Communication::CommunicationChannel, :count).by(1)
        end

        it 'stores the message to S3' do
          expect_any_instance_of(described_class).to receive(:store_message_to_s3).with(any_args)
          described_class.new(params: params).call
        end
      end

      context 'when communication and channels creation fails' do
        before do
          allow_any_instance_of(Communication::CommunicationMessage).to receive(:save).and_return(false)
        end

        it 'it does not persist the object' do
          response = described_class.new(params: params).call
          expect( response.success ).to be_falsey
          expect(response.item.persisted?).to be_falsey
        end

        it 'does not create a new communication or communication channel' do
          expect {  described_class.new(params: params).call }.to change(Communication::CommunicationMessage, :count).by(0)
            .and change(Communication::CommunicationChannel, :count).by(0)
        end
      end

      context 'when attachment size limit is exceeded' do
        before do
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
        end

        it 'returns an error response with attachment size error' do
          params[:public_api] = true
          params[:attachments] = [{ resource: 'large_file.pdf', size: 50.megabytes }]

          # Mock the exception to be raised during build_normal_attachments
          allow_any_instance_of(described_class).to receive(:build_normal_attachments)
            .and_raise(HelpdeskExceptions::AttachmentLimitException.new('Attachment limit exceeded. We allow only 40 MB.'))

          response = described_class.new(params: params).call

          expect(response.success).to be_falsey
          expect(response.error_options_present).to be_truthy
          expect(response.item.errors[:attachments]).to be_present
          expect(response.item.errors[:attachments].first).to include('Attachment limit exceeded')
        end

        it 'does not create a communication when attachment size limit is exceeded' do
          params[:public_api] = true
          params[:attachments] = [{ resource: 'large_file.pdf', size: 50.megabytes }]

          # Mock the exception to be raised during build_normal_attachments
          allow_any_instance_of(described_class).to receive(:build_normal_attachments)
            .and_raise(HelpdeskExceptions::AttachmentLimitException.new('Attachment limit exceeded. We allow only 40 MB.'))

          expect { described_class.new(params: params).call }.to change(Communication::CommunicationMessage, :count).by(0)
            .and change(Communication::CommunicationChannel, :count).by(0)
        end

        it 'adds error options for structured API response' do
          params[:public_api] = true
          params[:attachments] = [{ resource: 'large_file.pdf', size: 50.megabytes }]

          # Mock the exception to be raised during build_normal_attachments
          allow_any_instance_of(described_class).to receive(:build_normal_attachments)
            .and_raise(HelpdeskExceptions::AttachmentLimitException.new('Attachment limit exceeded. We allow only 40 MB.'))

          service = described_class.new(params: params)
          response = service.call

          expect(response.success).to be_falsey
          expect(response.item.error_options[:attachments]).to be_present
          expect(response.item.error_options[:attachments][:code]).to eq(:invalid_size)
          expect(response.item.error_options[:attachments][:message]).to include('Attachment limit exceeded')
        end

      end
    end

    context 'when delegator fails' do
      it 'returns an error response' do
        params[:sender_id] = Faker::Number.number(digits: 5).to_i
        response = described_class.new(params: params).call
        expect(response.success).to be_falsey
        expect(response.item.errors).to be_present
        expect(response.item.errors).to be_of_kind(:sender_id, :invalid_agent)
      end
    end

    context 'when delegator passes' do
      before do
        allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      end

      it 'returns a success response' do
        response = described_class.new(params: params).call
        expect(response.success).to be_truthy
        expect(response.item.persisted?).to be_truthy
      end
    end
  end

  describe '#communication_sender_id' do
    before { allow(CloudAdapter::Storage).to receive(:store).and_return(nil) }

    context 'when sender_id & sender_email are present in params' do
      it 'saves communication object with the sender_id from params' do
        response = described_class.new(params: params).call
        expect(response.success).to be_truthy
        expect(response.item.persisted?).to be_truthy
        expect(response.item.sender_id).to eq(params[:sender_id])
      end
    end

    context 'when sender_id is not present in params' do
      it 'saves communication object with the sender_id of user based on sender_email from params' do
        sender_id = params.delete(:sender_id)
        response = described_class.new(params: params).call
        expect(response.success).to be_truthy
        expect(response.item.persisted?).to be_truthy
        expect(response.item.sender_id).to eq(sender_id)
      end
    end

    context 'when sender_id & sender_email are not present in params' do
      it 'it does not persist the object' do
        response = described_class.new(params: params.except(*%i[sender_id sender_email])).call
        expect(response.success).to be_falsey
      end
    end
  end

  describe '#build_communication' do
    let(:service) { described_class.new(params: params) }
    let(:item) { double('CommunicationMessage') }

    before do
      allow(service).to receive(:item).and_return(item)
      allow(service).to receive(:params).and_return(params)
    end

    context 'when public_api is true and attachments are present' do
      it 'calls build_normal_attachments' do
        params[:public_api] = true
        params[:attachments] = [{ resource: 'file1' }]

        expect(service).to receive(:build_normal_attachments).with(item, params[:attachments])
        expect(service).to receive(:build_communication_record)
        expect(service).to receive(:build_communication_associations)
        expect(service).to receive(:build_communication_channels)

        service.send(:build_communication)
      end
    end

    context 'when public_api is false or attachments are not present' do
      it 'does not call build_normal_attachments' do
        params[:public_api] = false
        params[:attachments] = [{ resource: 'file1' }]

        expect(service).not_to receive(:build_normal_attachments)
        expect(service).to receive(:build_communication_record)
        expect(service).to receive(:build_communication_associations)
        expect(service).to receive(:build_communication_channels)

        service.send(:build_communication)
      end

      it 'does not call build_normal_attachments when attachments are nil' do
        params[:public_api] = true
        params[:attachments] = nil

        expect(service).not_to receive(:build_normal_attachments)
        expect(service).to receive(:build_communication_record)
        expect(service).to receive(:build_communication_associations)
        expect(service).to receive(:build_communication_channels)

        service.send(:build_communication)
      end
    end

    context 'when attachment size validation fails during build_communication' do
      let(:validator) { double('CommunicationValidation') }

      before do
        allow(service).to receive(:validator).and_return(validator)
        allow(validator).to receive(:errors).and_return(double('errors', add: true, any?: false))
        allow(validator).to receive(:error_options).and_return({})
      end

      it 'catches AttachmentLimitException and adds validation errors' do
        params[:public_api] = true
        params[:attachments] = [{ resource: 'file1' }]

        expect(service).to receive(:build_communication_record)
        expect(service).to receive(:build_communication_associations)
        expect(service).to receive(:build_communication_channels)
        expect(service).to receive(:build_normal_attachments).with(item, params[:attachments])
          .and_raise(HelpdeskExceptions::AttachmentLimitException.new('Attachment limit exceeded. We allow only 40 MB.'))

        expect(validator.errors).to receive(:add).with(:attachments, :invalid_size, message: 'Attachment limit exceeded. We allow only 40 MB.')

        # Ensure error_options is properly mocked as a hash
        allow(validator).to receive(:error_options).and_return({})

        # Expect the method to return early when exception is caught
        result = service.send(:build_communication)
        expect(result).to be_nil
      end
    end
  end
end
