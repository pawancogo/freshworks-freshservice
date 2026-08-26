# frozen_string_literal: true
require_relative '../../spec_helper'

describe ::Ticket::TicketDrop, 'Document Generation', type: :helper do
  include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
  include WorkspacesHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
    @category = create_service_category
  end

  let(:item) { create_service_item(@category.id) }
  let(:service_request) { create_service_request({ requester_id: @agent.id }) }

  describe 'service request ticket drop properties' do
    before(:each) do
      log_in(@agent)
    end

    context 'context-aware RTE field handling in service_item_fields' do
      before do
        allow(Account.current).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(Account.current).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(true)
      end

      it 'should sanitize RTE HTML to plain text for document generation context' do
        Sidekiq::Testing.inline! do
          timestamp = Time.now.to_i
          catalog_item = create_service_item(@category.id)

          # Add RTE field
          rte_field = get_field({ type: :custom_rich_text, label: "RTE Field #{timestamp}" })
          catalog_item.fields = [rte_field]
          catalog_item.save!
          catalog_item.reload

          # Create service request with RTE value
          SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: catalog_item.id, to_db: true})
          req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)

          # Set RTE field with HTML content including table
          rte_obj = catalog_item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
          req_item.build_requested_item_additional_value_ext
          req_item.requested_item_additional_value_ext.send("#{rte_obj.column_name}=",
            '<table><tr><th>Header</th></tr><tr><td>Data</td></tr></table><p>This is <strong>bold</strong> text</p>')
          req_item.requested_item_additional_value_ext.save!

          # Create TicketDrop with document generation context
          sr_drop = ::Ticket::TicketDrop.new(service_request)
          # Simulate Liquid context with rendering_context set
          mock_context = Liquid::Context.new({'rendering_context' => 'document'}, {}, {})
          sr_drop.context = mock_context

          # Get service_item_fields (returns HTML table structure with field values)
          service_item_fields = sr_drop.service_item_fields

          # Verify RTE content is sanitized to plain text (no HTML tags in the RTE value)
          # The wrapper table structure will still have HTML, but the RTE field content should be plain text
          expect(service_item_fields).to be_present
          expect(service_item_fields).to include('Header')
          expect(service_item_fields).to include('Data')
          expect(service_item_fields).to include('This is')
          expect(service_item_fields).to include('bold')
          expect(service_item_fields).to include('text')

          # The RTE field value itself should not contain nested HTML tags from the original content
          # Check that the RTE content between the field name and next field does not have the original HTML structure
          # Extract the RTE field value portion (after the field label and separator, before the next </tr>)
          # Structure: <td>Field Label</td><td>:</td><td>Field Value</td>
          rte_field_pattern = %r{RTE Field #{timestamp}.*?</td>\s*<td[^>]*>[^<]*</td>\s*<td[^>]*>\s*(.*?)\s*</td>}m
          match = service_item_fields.match(rte_field_pattern)
          expect(match).to be_present, 'Could not find RTE field content in output'

          rte_value = match[1].strip
          # The extracted RTE value should be plain text without the original HTML tags
          expect(rte_value).to include('Header')
          expect(rte_value).to include('Data')
          expect(rte_value).to include('bold')
          expect(rte_value).not_to include('<table>')
          expect(rte_value).not_to include('<th>')
          expect(rte_value).not_to include('<p>')
          expect(rte_value).not_to include('<strong>')
        end
      end

      it 'should preserve RTE HTML for email notification context (no @rendering_context set)' do
        Sidekiq::Testing.inline! do
          timestamp = Time.now.to_i
          catalog_item = create_service_item(@category.id)

          # Add RTE field
          rte_field = get_field({ type: :custom_rich_text, label: "RTE Field #{timestamp}" })
          catalog_item.fields = [rte_field]
          catalog_item.save!
          catalog_item.reload

          # Create service request with RTE value
          SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: catalog_item.id, to_db: true})
          req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)

          # Set RTE field with HTML content
          rte_obj = catalog_item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
          req_item.build_requested_item_additional_value_ext
          req_item.requested_item_additional_value_ext.send("#{rte_obj.column_name}=",
            '<p>This is <strong>bold</strong> and <em>italic</em> text</p>')
          req_item.requested_item_additional_value_ext.save!

          # Create TicketDrop WITHOUT setting document generation context (email flow)
          sr_drop = ::Ticket::TicketDrop.new(service_request)

          # Get service_item_fields
          service_item_fields = sr_drop.service_item_fields

          # Verify RTE content preserves HTML tags for email rendering
          expect(service_item_fields).to be_present
          expect(service_item_fields).to include('<p>')
          expect(service_item_fields).to include('<strong>')
          expect(service_item_fields).to include('<em>')
          expect(service_item_fields).to include('bold')
          expect(service_item_fields).to include('italic')
        end
      end
    end
  end
end
