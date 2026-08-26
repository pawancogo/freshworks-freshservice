# frozen_string_literal: true
require 'spec_helper'

describe Mobile::Actions::Ticket do
  include Catalog::ItemHelper
  include AttachmentHelper

  context 'validate lookup field creation' do
    before_all do
      @category = create_service_category
      @item = create_service_item_with_lookup_fields(@category.id)
    end

    it 'should get lookup field values' do
      service_request = create_service_request
      req_item = create_catalog_requested_item(service_request.id, @item.id, 1)
      mobile_obj = Object.new.extend(Mobile::Actions::Ticket)
      response = mobile_obj.safe_send(:fetch_item_fields, @item.fields.first, req_item)
      expect(response.dig(:col_type)).to eq('lookup_bigint')
      req_item.destroy!
      service_request.destroy!
    end
  end

  describe '# ' do
    let(:mobile_obj) { Object.new.extend(Mobile::Actions::Ticket) }

    context 'when field is a standard field (else branch: fetch_field_value_for_approvals)' do
      it 'returns field value via fetch_field_value_for_approvals for custom_text field' do
        category = create_service_category
        item = create_service_item_with_custom_text_field(category.id, displayed_to_approver: true)
        service_request = create_service_request
        req_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.first
        rv = req_item.build_requested_item_value
        rv.send("#{field.column_name}=", 'test value')
        rv.save!

        response = mobile_obj.safe_send(:fetch_item_fields, field, req_item)

        expect(response[:col_type]).to eq('text')
        expect(response[:field_value]).to eq('test value')
        req_item.destroy!
        service_request.destroy!
      end
    end

    context 'when field is a rich text field (else branch: fetch_field_value_for_approvals)' do
      it 'returns RTE value via fetch_field_value_for_approvals' do
        category = create_service_category
        item = create_service_item_with_rte_field(category.id)
        service_request = create_service_request
        req_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.first
        ext = req_item.build_requested_item_additional_value_ext
        ext.send("#{field.column_name}=", '<p>Rich text content</p>')
        ext.save!

        response = mobile_obj.safe_send(:fetch_item_fields, field, req_item)

        expect(response[:col_type]).to eq('rich_text')
        expect(response[:field_value]).to eq('<p>Rich text content</p>')
        req_item.destroy!
        service_request.destroy!
      end
    end
  end

  describe '#collect_attachments' do
    let_it_be(:ticket) { @account.tickets.first }
    let(:mobile_obj) { Object.new.extend(Mobile::Actions::Ticket) }

    before_all do
      @category = create_service_category
      @item = create_service_item(@category.id)
    end

    context 'when ticket has both attachments and requested_item_attachments' do
      it 'combines both into a single array with correct attributes' do
        service_request = create_service_request
        req_item = create_catalog_requested_item(service_request.id, @item.id, 1)

        # Create ticket attachment
        ticket_attachment = create_attachment_for_request_item('attachments', 'spec/fixtures/files/tables.docx', service_request)

        # Create requested item attachment
        req_item_attachment = create_attachment_for_request_item('attachments', 'spec/fixtures/files/word_sample.docx', req_item)

        allow(mobile_obj).to receive(:attachments).and_return([ticket_attachment])
        allow(mobile_obj).to receive(:requested_item_attachments).and_return([req_item_attachment])

        result = mobile_obj.collect_attachments

        expect(result).to be_an(Array)
        expect(result.size).to eq(2)

        # Verify first attachment (ticket attachment)
        expect(result.first[:content_file_name]).to eq('tables.docx')
        expect(result.first[:id]).to eq(ticket_attachment.id)
        expect(result.first[:content_content_type]).to eq(ticket_attachment.content_content_type)
        expect(result.first[:content_file_size]).to eq(ticket_attachment.content_file_size)

        # Verify second attachment (requested item attachment)
        expect(result.second[:content_file_name]).to eq('word_sample.docx')
        expect(result.second[:id]).to eq(req_item_attachment.id)
        expect(result.second[:content_content_type]).to eq(req_item_attachment.content_content_type)
        expect(result.second[:content_file_size]).to eq(req_item_attachment.content_file_size)

        # Cleanup
        req_item.destroy!
        service_request.destroy!
      end
    end

    context 'when ticket has only attachments' do
      it 'returns only ticket attachments' do
        service_request = create_service_request
        ticket_attachment = create_attachment_for_request_item('attachments', 'spec/fixtures/files/tables.docx', service_request)

        allow(mobile_obj).to receive(:attachments).and_return([ticket_attachment])
        allow(mobile_obj).to receive(:requested_item_attachments).and_return(nil)

        result = mobile_obj.collect_attachments

        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
        expect(result.first[:content_file_name]).to eq('tables.docx')
        expect(result.first[:id]).to eq(ticket_attachment.id)

        service_request.destroy!
      end
    end

    context 'when ticket has only requested_item_attachments' do
      it 'returns only requested item attachments' do
        service_request = create_service_request
        req_item = create_catalog_requested_item(service_request.id, @item.id, 1)
        req_item_attachment = create_attachment_for_request_item('attachments', 'spec/fixtures/files/word_sample.docx', req_item)

        allow(mobile_obj).to receive(:attachments).and_return(nil)
        allow(mobile_obj).to receive(:requested_item_attachments).and_return([req_item_attachment])

        result = mobile_obj.collect_attachments

        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
        expect(result.first[:content_file_name]).to eq('word_sample.docx')
        expect(result.first[:id]).to eq(req_item_attachment.id)

        req_item.destroy!
        service_request.destroy!
      end
    end

    context 'when ticket has no attachments at all' do
      it 'returns an empty array' do
        allow(mobile_obj).to receive(:attachments).and_return(nil)
        allow(mobile_obj).to receive(:requested_item_attachments).and_return(nil)

        result = mobile_obj.collect_attachments

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end
  end
end
