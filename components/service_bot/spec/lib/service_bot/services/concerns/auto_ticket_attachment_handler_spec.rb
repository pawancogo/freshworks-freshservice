# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::Concerns::AutoTicketAttachmentHandler, type: :unit do
  include TicketHelper

  # Create a test class that includes the concern
  let(:test_class) do
    Class.new do
      include ServiceBot::Services::Concerns::AutoTicketAttachmentHandler

      attr_accessor :params

      def initialize(params)
        @params = params
      end
    end
  end

  before_all do
    @agent.make_current
  end

  let(:processed_attachments_data) do
    [
      { 'id' => 'F123', 'file_name' => 'image.png', 'file_size' => 1234 },
      { 'id' => 'F456', 'file_name' => 'doc.pdf', 'file_size' => 5678 }
    ]
  end

  let(:params_with_attachments) do
    {
      channel_context: {
        channel_type: 'SLACK',
        channel_unique_id: 'WORKSPACE123'
      },
      responses: [
        {
          intent_type: 'unknown',
          intent_meta: {
            attachment_processing_summary: {
              processed_attachments: processed_attachments_data
            }
          }
        }
      ]
    }.with_indifferent_access
  end

  let(:params_without_attachments) do
    {
      channel_context: {
        channel_type: 'SLACK',
        channel_unique_id: 'WORKSPACE123'
      },
      responses: [
        {
          intent_type: 'unknown',
          intent_meta: {}
        }
      ]
    }.with_indifferent_access
  end

  describe '#associate_attachments_to_model' do
    context 'when processed_attachments is blank' do
      it 'returns early without associating attachments' do
        handler = test_class.new(params_without_attachments)
        model = double('Model')

        expect(ServiceBot::AttachmentAssociator).not_to receive(:limited_attachment_ids)
        expect(ServiceBot::AttachmentAssociator).not_to receive(:associate)

        handler.send(:associate_attachments_to_model, model)
      end
    end

    context 'when processed_attachments is present' do
      let(:saved_attachments_hash) do
        {
          'F123' => double('Attachment1', id: 1, content_file_size: 1234),
          'F456' => double('Attachment2', id: 2, content_file_size: 5678)
        }
      end

      it 'associates attachments to the model' do
        handler = test_class.new(params_with_attachments)
        model = double('Model')
        attachment_repo = double('AttachmentRepository', saved_attachments: saved_attachments_hash)

        allow(ServiceBot::Utils::AttachmentRepository).to receive(:new).and_return(attachment_repo)
        allow(ServiceBot::AttachmentAssociator).to receive(:limited_attachment_ids)
          .with(saved_attachments_hash.values)
          .and_return([1, 2])
        allow(ServiceBot::AttachmentAssociator).to receive(:associate)

        handler.send(:associate_attachments_to_model, model)

        expect(ServiceBot::AttachmentAssociator).to have_received(:associate).with([1, 2], model: model)
      end
    end

    context 'when an error occurs' do
      it 'logs error and does not raise exception' do
        handler = test_class.new(params_with_attachments)
        model = double('Model')

        allow(handler).to receive(:saved_attachments).and_raise(StandardError, 'Connection error')
        allow(Rails.logger).to receive(:error)

        expect { handler.send(:associate_attachments_to_model, model) }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/Failed to associate attachments: Connection error/)
      end
    end
  end

  describe '#processed_attachments' do
    it 'returns processed_attachments from params when present' do
      handler = test_class.new(params_with_attachments)
      expect(handler.send(:processed_attachments)).to eq(processed_attachments_data)
    end

    it 'returns empty array when processed_attachments is nil' do
      handler = test_class.new(params_without_attachments)
      expect(handler.send(:processed_attachments)).to eq([])
    end
  end

  describe '#saved_attachments' do
    context 'when processed_attachments is blank' do
      it 'returns empty hash without calling AttachmentRepository' do
        handler = test_class.new(params_without_attachments)

        expect(ServiceBot::Utils::AttachmentRepository).not_to receive(:new)
        expect(handler.send(:saved_attachments)).to eq({})
      end
    end

    context 'when processed_attachments is present' do
      it 'calls AttachmentRepository and returns saved attachments' do
        handler = test_class.new(params_with_attachments)
        saved_attachments_hash = { 'F123' => double('Attachment') }
        attachment_repo = double('AttachmentRepository', saved_attachments: saved_attachments_hash)

        allow(ServiceBot::Utils::AttachmentRepository).to receive(:new)
          .with(params: {
            channel_type: 'SLACK',
            channel_unique_id: 'WORKSPACE123',
            attachments: processed_attachments_data
          })
          .and_return(attachment_repo)

        expect(handler.send(:saved_attachments)).to eq(saved_attachments_hash)
      end

      it 'memoizes the result' do
        handler = test_class.new(params_with_attachments)
        saved_attachments_hash = { 'F123' => double('Attachment') }
        attachment_repo = double('AttachmentRepository', saved_attachments: saved_attachments_hash)

        allow(ServiceBot::Utils::AttachmentRepository).to receive(:new).and_return(attachment_repo)

        # Call twice
        handler.send(:saved_attachments)
        handler.send(:saved_attachments)

        # Should only call AttachmentRepository.new once
        expect(ServiceBot::Utils::AttachmentRepository).to have_received(:new).once
      end
    end
  end

  describe '#attachment_context' do
    it 'returns correct context hash' do
      handler = test_class.new(params_with_attachments)
      expected_context = {
        channel_type: 'SLACK',
        channel_unique_id: 'WORKSPACE123',
        attachments: processed_attachments_data
      }
      expect(handler.send(:attachment_context)).to eq(expected_context)
    end

    it 'handles nil values in channel_context' do
      nil_params = {
        channel_context: {},
        responses: [{ intent_meta: { attachment_processing_summary: { processed_attachments: [] } } }]
      }.with_indifferent_access
      handler = test_class.new(nil_params)

      expected_context = {
        channel_type: nil,
        channel_unique_id: nil,
        attachments: []
      }
      expect(handler.send(:attachment_context)).to eq(expected_context)
    end
  end
end
