# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper
  include NoteHelper

  describe 'liquidize_attachments / liquidize_comment with resolved_portal' do
    before_all do
      stub_fake_services
      stub_request(:post, 'https://mailservice-internal.email-stag.com/api/v1/antivirus/scan')
        .to_return(status: 200, body: '', headers: {})

      @ticket_with_attachment = create_ticket({
        status: 2,
        attachments: {
          resource: File.new(Rails.root.join('spec/fixtures/files/attachment.txt')),
          description: Faker::Lorem.characters(number: 10)
        }
      })
    end

    context 'liquidize_attachments with resolved_portal' do
      let(:resolved_portal) { double('Portal', host: 'portal.example.com', url_protocol: 'https') }

      it 'uses resolved portal host and protocol when resolved_portal is provided' do
        result = @ticket_with_attachment.liquidize_attachments(
          @ticket_with_attachment.attachments,
          resolved_portal: resolved_portal
        )
        expect(result).to include('portal.example.com')
      end

      it 'falls back to default portal_host and url_protocol when resolved_portal is nil' do
        result = @ticket_with_attachment.liquidize_attachments(
          @ticket_with_attachment.attachments,
          resolved_portal: nil
        )
        expect(result).to include(@ticket_with_attachment.portal_host)
      end
    end

    context 'liquidize_comment with resolved_portal' do
      let(:resolved_portal) { double('Portal', host: 'comment-portal.example.com', url_protocol: 'https') }

      it 'passes resolved_portal to liquidize_attachments when comment has attachments' do
        note = create_note(
          ticket_id: @ticket_with_attachment.id,
          body: 'test comment',
          user_id: @agent.id,
          source: @ticket_with_attachment.source
        )
        attachment = @account.attachments.build(
          content: ActionDispatch::Http::UploadedFile.new(
            filename: 'image.gif',
            tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))
          ),
          attachable_type: 'Helpdesk::Note'
        )
        attachment.attachable_id = note.id
        attachment.save!

        result = @ticket_with_attachment.liquidize_comment(note.reload, resolved_portal: resolved_portal)
        expect(result).to include('comment-portal.example.com')
        expect(result).to include('Attachments')
      end

      it 'returns comment without attachment URLs when comment has no attachments' do
        note = create_note(
          ticket_id: @ticket_with_attachment.id,
          body: 'test comment without attachments',
          user_id: @agent.id,
          source: @ticket_with_attachment.source
        )

        result = @ticket_with_attachment.liquidize_comment(note, resolved_portal: resolved_portal)
        expect(result).to include('test comment without attachments')
        expect(result).not_to include('Attachments')
      end
    end
  end
end
