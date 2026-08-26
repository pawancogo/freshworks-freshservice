# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::AttachmentDrop do
  include AttachmentHelper
  include TicketHelper

  setup :activate_authlogic

  before do
    @account.make_current
    @agent.make_current
    ActsAsTenant.current_tenant = @account
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    file = fixture_file_upload('/attachment.txt', 'plain/text', :binary)
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject,
                    priority: 2, status: 3, type: 'Incident', source: 1, tags: tags,
                    due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601,
                    attachments: {resource: file, description:Faker::Lorem.characters(number: 10)},
                    requester_id: @agent.id
    }
    @ticket = create_ticket(params_hash)
    @ticket.save
    @attachment = @ticket.attachments.first
    @attachment_drop = described_class.new(@attachment)
  end

  it 'should return url for attachment' do
    expect(@attachment_drop.url).should_not be_blank
    expect(@attachment_drop.delete_url).to eql("/helpdesk/attachments/#{@attachment.id}")
  end

  it 'should return thumbnail for attachment' do
    expect(@attachment_drop.thumbnail).should_not be_blank
    # expect(@attachment_drop.thumbnail).to eql("#{$asset_sync_https_url.sample}/assets/portal/file-type/def.png")
  end

  it 'should return thumbnail for image attachment' do
    attachment = @account.attachments.build({ content: fixture_file_upload('index.jpeg', 'image/jpeg') })
    attachment.save
    attachment_drop = described_class.new(attachment)
    expect(attachment_drop.thumbnail).should_not be_blank
    expect(attachment_drop.thumbnail).to eql("/images/helpdesk/attachments/#{attachment.id}/thumb")
  end

  it 'should return attachment extension' do
    expect(@attachment_drop.extension).to eq('txt')
  end

  it 'should return attachment name' do
    expect(@attachment_drop.filename).to eq('attachment.txt')
  end

  it 'should return attachment size' do
    expect(@attachment_drop.size).to eql("#{@attachment.content_file_size} Bytes")
  end

  it 'should return if attachment is image' do
    expect(@attachment_drop.is_image?).to eq(false)
  end

  it 'should return attachment delete url' do
    expect(@attachment_drop.delete_url).should_not be_blank
    expect(@attachment_drop.delete_url).to eql("/helpdesk/attachments/#{@attachment.id}")
  end

  describe 'document attachment methods with feature flag' do
    let(:requested_document) { double('RequestedDocument', active: true, updated_at: Time.current) }
    let(:requested_item) { double('RequestedItem') }
    let(:item) { double('Item', name: 'Test Item') }
    let(:doc_attachment) do
      double('Attachment', attachable: requested_document).tap do |d|
        allow(d).to receive(:attachable_type).and_return('Catalog::RequestedDocument')
      end
    end
    let(:doc_attachment_drop) { described_class.new(doc_attachment) }

    before do
      allow(requested_item).to receive(:item).and_return(item)
      allow(requested_document).to receive(:requested_item).and_return(requested_item)
    end

    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'handles active method for Catalog::RequestedDocument attachments' do
        expect(doc_attachment_drop.active).to eq(true)
      end

      it 'handles last_modified_at for Catalog::RequestedDocument attachments' do
        allow(Time).to receive(:current).and_return(Time.zone.parse('2024-01-01 12:00:00'))
        allow(requested_document).to receive(:updated_at).and_return(Time.current)
        expect(doc_attachment_drop.last_modified_at).to be_present
      end

      it 'handles requested_item_name for Catalog::RequestedDocument attachments' do
        expect(doc_attachment_drop.requested_item_name).to eq('Test Item')
      end

      it 'handles active method for Helpdesk::Note attachments when flag is enabled' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable: note)
        allow(note_attachment).to receive(:attachable_type).and_return('Helpdesk::Note')
        note_attachment_drop = described_class.new(note_attachment)

        expect(note_attachment_drop.active).to eq(true)
      end

      it 'handles last_modified_at for Helpdesk::Note attachments when flag is enabled' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable: note)
        allow(note_attachment).to receive(:attachable_type).and_return('Helpdesk::Note')
        note_attachment_drop = described_class.new(note_attachment)
        allow(Time).to receive(:current).and_return(Time.zone.parse('2024-01-01 12:00:00'))
        allow(requested_document).to receive(:updated_at).and_return(Time.current)

        expect(note_attachment_drop.last_modified_at).to be_present
      end

      it 'handles requested_item_name for Helpdesk::Note attachments when flag is enabled' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable: note)
        allow(note_attachment).to receive(:attachable_type).and_return('Helpdesk::Note')
        note_attachment_drop = described_class.new(note_attachment)

        expect(note_attachment_drop.requested_item_name).to eq('Test Item')
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'handles active method for Note attachments' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable_type: 'Helpdesk::Note', attachable: note)
        note_attachment_drop = described_class.new(note_attachment)

        expect(note_attachment_drop.active).to eq(true)
      end

      it 'handles last_modified_at for Note attachments' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable_type: 'Helpdesk::Note', attachable: note)
        note_attachment_drop = described_class.new(note_attachment)
        allow(Time).to receive(:current).and_return(Time.zone.parse('2024-01-01 12:00:00'))
        allow(requested_document).to receive(:updated_at).and_return(Time.current)

        expect(note_attachment_drop.last_modified_at).to be_present
      end

      it 'handles requested_item_name for Note attachments' do
        note = double('Note', requested_document: requested_document)
        note_attachment = double('Attachment', attachable_type: 'Helpdesk::Note', attachable: note)
        note_attachment_drop = described_class.new(note_attachment)

        expect(note_attachment_drop.requested_item_name).to eq('Test Item')
      end
    end
  end
end
