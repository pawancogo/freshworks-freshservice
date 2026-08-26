# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::AutoTicketCreation, type: :unit do
  include TicketHelper

  before_all do
    @agent.make_current
  end

  let(:params) do
    {
      channel_context: {
        user_id: @agent.id,
        channel_type: 'SLACK'
      }
    }.with_indifferent_access
  end

  let(:user_query) { 'Need help with printer' }

  describe '#execute' do
    context 'when ticket creation succeeds' do
      it 'creates a ticket and returns true' do
        service = described_class.new(params: params, user_query: user_query)
        expect(service.execute).to be true
        expect(service.ticket).to be_present
        expect(service.ticket.subject).to eq("Request for #{@agent.name}")
        expect(service.valid?).to be true
      end

      it 'sets correct ticket attributes' do
        handover_config = { SLACK: { ticket_tag: 'auto_slack_tag' } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))

        service = described_class.new(params: params, user_query: user_query)
        service.execute

        expect(service.ticket.source).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:slack])
        expect(service.ticket.tag_names).to include('auto_slack_tag')
      end
    end

    context 'when ticket creation fails' do
      it 'catches exception, logs error, and returns false' do
        service = described_class.new(params: params, user_query: user_query)
        allow(Account.current.tickets).to receive(:new).and_raise(StandardError, 'Database error')
        allow(Rails.logger).to receive(:error)

        expect(service.execute).to be false
        expect(service.valid?).to be false
        expect(service.errors[:ticket_creation]).to include('Database error')
        expect(Rails.logger).to have_received(:error).with(/Auto ticket creation failed: Database error/)
      end
    end
  end

  describe '#valid?' do
    it 'returns true when no errors' do
      service = described_class.new(params: params, user_query: user_query)
      expect(service.valid?).to be true
    end

    it 'returns false after failed execution' do
      service = described_class.new(params: params, user_query: user_query)
      allow(Account.current.tickets).to receive(:new).and_raise(StandardError, 'Error')
      service.execute
      expect(service.valid?).to be false
    end
  end

  describe 'private methods' do
    describe '#user' do
      it 'returns user when found' do
        service = described_class.new(params: params, user_query: user_query)
        expect(service.send(:user)).to eq(@agent)
      end

      it 'falls back to system user when user not found' do
        invalid_params = params.deep_merge(channel_context: { user_id: -999 })
        service = described_class.new(params: invalid_params, user_query: user_query)
        expect(service.send(:user)).to eq(Account.current.system_user_from_cache)
      end

      it 'falls back to system user when user_id is nil' do
        nil_params = params.deep_merge(channel_context: { user_id: nil })
        service = described_class.new(params: nil_params, user_query: user_query)
        expect(service.send(:user)).to eq(Account.current.system_user_from_cache)
      end
    end

    describe '#ticket_tag' do
      it 'returns tag from config when present' do
        handover_config = { SLACK: { ticket_tag: 'auto_ticket_slack' } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))

        service = described_class.new(params: params, user_query: user_query)
        expect(service.send(:ticket_tag)).to eq('auto_ticket_slack')
      end

      it 'returns nil when config is nil' do
        allow(Config).to receive(:agent_handover_links).and_return(nil)

        service = described_class.new(params: params, user_query: user_query)
        expect(service.send(:ticket_tag)).to be_nil
      end

      it 'returns nil when channel_type is nil' do
        nil_channel_params = params.deep_merge(channel_context: { channel_type: nil })
        handover_config = { SLACK: { ticket_tag: 'auto_ticket_slack' } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))

        service = described_class.new(params: nil_channel_params, user_query: user_query)
        expect(service.send(:ticket_tag)).to be_nil
      end
    end

    describe '#ticket_description' do
      it 'includes user query' do
        service = described_class.new(params: params, user_query: user_query)
        expect(service.send(:ticket_description)).to include('Need help with printer')
      end

      it 'strips slack archive links from user query' do
        query_with_link = 'help me [https://workspace.slack.com/archives/C123/p456](https://workspace.slack.com/archives/C123/p456)'
        service = described_class.new(params: params, user_query: query_with_link)
        description = service.send(:ticket_description)
        expect(description).to include('help me')
        expect(description).not_to include('slack.com/archives')
      end

      it 'handles user query with only slack archive link' do
        query_with_only_link = '[https://workspace.slack.com/archives/C123/p456](https://workspace.slack.com/archives/C123/p456)'
        service = described_class.new(params: params, user_query: query_with_only_link)
        description = service.send(:ticket_description)
        expect(description).to include('User Query:')
        expect(description).not_to include('slack.com/archives')
      end
    end

    describe '#associate_attachments_to_model' do
      let(:params_with_attachments) do
        params.deep_merge(
          responses: [{
            intent_meta: {
              attachment_processing_summary: {
                processed_attachments: [
                  { 'id' => 'F123', 'file_name' => 'image.png', 'file_size' => 1234 }
                ]
              }
            }
          }]
        )
      end

      it 'associates attachments when processed_attachments is present' do
        service = described_class.new(params: params_with_attachments, user_query: user_query)
        ticket = double('Ticket')
        saved_attachments = { 'F123' => double('Attachment', id: 1, content_file_size: 1234) }
        attachment_repo = double('AttachmentRepository', saved_attachments: saved_attachments)

        allow(ServiceBot::Utils::AttachmentRepository).to receive(:new).and_return(attachment_repo)
        allow(ServiceBot::AttachmentAssociator).to receive(:limited_attachment_ids).and_return([1])
        allow(ServiceBot::AttachmentAssociator).to receive(:associate)

        service.send(:associate_attachments_to_model, ticket)

        expect(ServiceBot::AttachmentAssociator).to have_received(:associate).with([1], model: ticket)
      end

      it 'does not associate attachments when processed_attachments is empty' do
        service = described_class.new(params: params, user_query: user_query)

        expect(ServiceBot::AttachmentAssociator).not_to receive(:associate)
        service.send(:associate_attachments_to_model, double('Ticket'))
      end
    end
  end
end
