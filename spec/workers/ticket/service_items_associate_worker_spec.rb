# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ticket::ServiceItemsAssociateWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:ticket) { double('Ticket', id: 123, source: 19) }
  let(:catalog_item) { double('CatalogItem', display_id: 1) }
  let(:service_items) { [{ 'id' => 1, 'quantity' => 2, 'custom_fields' => {} }] }
  let(:source_id) { 55 }
  let(:worker_args) do
    {
      ticket_id: ticket.id,
      items: service_items,
      source_entity_id: source_id
    }
  end

  before do
    system_user = double('User', id: 1)
    account = double('Account')
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:esm_default_service_items?).and_return(true)
    allow(account).to receive(:system_user_from_cache).and_return(system_user)
    allow(account).to receive(:id).and_return(1)
    allow(account).to receive(:features_included?).with(:custom_translations).and_return(false)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  describe '#perform' do
    let(:scoper) { double('Scoper') }
    let(:catalog_scoper) { double('CatalogScoper') }

    before do
      allow(worker).to receive(:scoper).and_return(scoper)
      allow(worker).to receive(:catalog_scoper).and_return(catalog_scoper)
      allow(scoper).to receive(:find_by).with(id: ticket.id).and_return(ticket)
      allow(catalog_scoper).to receive(:index_by).and_return({ 1 => catalog_item })
    end

    context 'when both service items and journey request should be associated' do
      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(true)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end

      it 'calls associate_items_to_ticket' do
        expect(worker).to receive(:associate_items_to_ticket)
        worker.perform(worker_args)
      end

      it 'calls associate_request with correct parameters' do
        expect(worker).to receive(:associate_request).with(ticket, source_id)
        worker.perform(worker_args)
      end

      it 'logs success message' do
        expect(Rails.logger).to receive(:info).with('Associated all catalog items')
        worker.perform(worker_args)
      end
    end

    context 'when only service items should be associated' do
      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end

      it 'calls associate_items_to_ticket' do
        expect(worker).to receive(:associate_items_to_ticket)
        worker.perform(worker_args)
      end

      it 'does not call associate_request' do
        expect(worker).not_to receive(:associate_request)
        worker.perform(worker_args)
      end
    end

    context 'when only journey request should be associated' do
      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(false)
        allow(worker).to receive(:should_associate_request?).and_return(true)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end

      it 'does not call associate_items_to_ticket' do
        expect(worker).not_to receive(:associate_items_to_ticket)
        worker.perform(worker_args)
      end

      it 'calls associate_request with correct parameters' do
        expect(worker).to receive(:associate_request).with(ticket, source_id)
        worker.perform(worker_args)
      end
    end

    context 'when neither should be associated' do
      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(false)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end

      it 'does not call associate_items_to_ticket' do
        expect(worker).not_to receive(:associate_items_to_ticket)
        worker.perform(worker_args)
      end

      it 'does not call associate_request' do
        expect(worker).not_to receive(:associate_request)
        worker.perform(worker_args)
      end
    end

    context 'when an error occurs' do
      let(:error) { StandardError.new('Worker failed') }

      before do
        allow(worker).to receive(:should_associate_service_items?).and_raise(error)
        allow(worker).to receive(:handle_error)
      end

      it 'calls handle_error' do
        expect(worker).to receive(:handle_error).with(error)
        worker.perform(worker_args)
      end
    end

    context 'when flexible_mode is true' do
      let(:required_field) { double('Field', name: 'cf_required', label: 'Required Field', required: true, formula_field?: false, nested_field?: false) }
      let(:catalog_item_with_required) { double('CatalogItem', display_id: 1, name: 'Test Item') }
      let(:flexible_worker_args) do
        {
          ticket_id: ticket.id,
          items: [{ 'id' => 1, 'quantity' => 1, 'custom_fields' => {} }],
          source_entity_id: nil,
          flexible_mode: true
        }
      end

      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:collect_missing_mandatory_fields).and_return({ 1 => { catalog_item: catalog_item_with_required, fields: [required_field] } })
      end

      it 'calls add_note when missing mandatory fields' do
        expect(worker).to receive(:add_note).with({ 1 => { catalog_item: catalog_item_with_required, fields: [required_field] } })
        worker.perform(flexible_worker_args)
      end

      it 'assigns flexible_mode from args to instance variable' do
        allow(worker).to receive(:add_note)
        worker.perform(flexible_worker_args)
        expect(worker.instance_variable_get(:@flexible_mode)).to eq(true)
      end
    end

    context 'when flexible_mode is true and no missing mandatory fields' do
      let(:flexible_worker_args_no_missing) do
        {
          ticket_id: ticket.id,
          items: [{ 'id' => 1, 'quantity' => 1, 'custom_fields' => { 'cf_required' => 'value' } }],
          source_entity_id: nil,
          flexible_mode: true
        }
      end

      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:collect_missing_mandatory_fields).and_return({})
      end

      it 'does not call add_note' do
        expect(worker).not_to receive(:add_note)
        worker.perform(flexible_worker_args_no_missing)
      end
    end

    context 'when flexible_mode is false' do
      let(:worker_args_no_flexible) do
        {
          ticket_id: ticket.id,
          items: service_items,
          source_entity_id: nil,
          flexible_mode: false
        }
      end

      before do
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
      end

      it 'does not call add_note' do
        expect(worker).not_to receive(:add_note)
        worker.perform(worker_args_no_flexible)
      end
    end

    context 'when esm_default_service_items feature flag is disabled' do
      let(:worker_args_with_flexible) do
        {
          ticket_id: ticket.id,
          items: [{ 'id' => 1, 'quantity' => 1, 'custom_fields' => {} }],
          source_entity_id: nil,
          flexible_mode: true
        }
      end

      before do
        allow(Account.current).to receive(:esm_default_service_items?).and_return(false)
        allow(worker).to receive(:should_associate_service_items?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
      end

      it 'does not collect missing mandatory fields' do
        expect(worker).not_to receive(:collect_missing_mandatory_fields)
        worker.perform(worker_args_with_flexible)
      end

      it 'does not call add_note' do
        expect(worker).not_to receive(:add_note)
        worker.perform(worker_args_with_flexible)
      end

      it 'sets flexible_mode to false' do
        worker.perform(worker_args_with_flexible)
        expect(worker.instance_variable_get(:@flexible_mode)).to eq(false)
      end
    end
  end

  describe '#collect_missing_mandatory_fields' do
    let(:required_field) { double('Field', name: 'cf_required', label: 'Required Field', required: true, formula_field?: false, nested_field?: false) }
    let(:optional_field) { double('Field', name: 'cf_optional', label: 'Optional Field', required: false) }
    let(:formula_field) { double('Field', name: 'cf_formula', label: 'Formula Field', required: true, formula_field?: true, nested_field?: false) }
    let(:nested_field) { double('Field', name: 'cf_nested', label: 'Nested Field', required: true, formula_field?: false, nested_field?: true) }
    let(:catalog_item_with_fields) do
      double('CatalogItem',
        display_id: 1,
        name: 'Test Item',
        non_content_visible_fields: [required_field, optional_field, formula_field, nested_field]
      )
    end

    before do
      worker.instance_variable_set(:@items, [{ 'id' => 1, 'custom_fields' => {} }])
      worker.instance_variable_set(:@catalog_items, { 1 => catalog_item_with_fields })
    end

    context 'when items are not present' do
      it 'returns empty hash' do
        worker.instance_variable_set(:@items, nil)
        result = worker.send(:collect_missing_mandatory_fields)
        expect(result).to eq({})
      end
    end

    context 'when catalog item is not found' do
      it 'skips that item' do
        worker.instance_variable_set(:@items, [{ 'id' => 999, 'custom_fields' => {} }])
        result = worker.send(:collect_missing_mandatory_fields)
        expect(result).to eq({})
      end
    end

    context 'when missing mandatory fields exist' do
      it 'collects missing fields for the item' do
        result = worker.send(:collect_missing_mandatory_fields)
        expect(result.keys).to include(1)
        expect(result[1][:catalog_item]).to eq(catalog_item_with_fields)
        expect(result[1][:fields]).to include(required_field)
        expect(result[1][:fields]).not_to include(optional_field)
        expect(result[1][:fields]).not_to include(formula_field)
        expect(result[1][:fields]).not_to include(nested_field)
      end
    end

    context 'when no missing mandatory fields' do
      it 'returns empty hash' do
        worker.instance_variable_set(:@items, [{ 'id' => 1, 'custom_fields' => { 'cf_required' => 'value' } }])
        result = worker.send(:collect_missing_mandatory_fields)
        expect(result).to eq({})
      end
    end

    context 'when custom_fields is nil' do
      it 'treats it as empty hash' do
        worker.instance_variable_set(:@items, [{ 'id' => 1, 'custom_fields' => nil }])
        result = worker.send(:collect_missing_mandatory_fields)
        expect(result.keys).to include(1)
        expect(result[1][:fields]).to include(required_field)
      end
    end
  end

  describe '#add_note' do
    let(:catalog_item) { double('CatalogItem', name: 'Test Item') }
    let(:required_field) { double('Field', label: 'Required Field') }
    let(:missing_by_item) { { 1 => { catalog_item: catalog_item, fields: [required_field] } } }
    let(:note) { double('Note', account_id: nil) }
    let(:feedback) { '<p>Test feedback</p>' }

    before do
      worker.instance_variable_set(:@ticket, ticket)
      allow(worker).to receive(:build_mandatory_fields_missing_feedback).with(missing_by_item).and_return(feedback)
      allow(ticket).to receive(:notes).and_return(double('NotesCollection', build: note))
      allow(note).to receive(:account_id=)
      allow(note).to receive(:save_note)
    end

    it 'builds feedback message' do
      expect(worker).to receive(:build_mandatory_fields_missing_feedback).with(missing_by_item)
      worker.send(:add_note, missing_by_item)
    end

    it 'creates a private note with correct attributes' do
      expect(ticket.notes).to receive(:build).with(
        user_id: 1,
        note_body_attributes: { body: anything, body_html: feedback },
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
        private: true
      ).and_return(note)
      worker.send(:add_note, missing_by_item)
    end

    it 'sets account_id on the note' do
      expect(note).to receive(:account_id=).with(1)
      worker.send(:add_note, missing_by_item)
    end

    it 'saves the note' do
      expect(note).to receive(:save_note)
      worker.send(:add_note, missing_by_item)
    end

    context 'when feedback is blank' do
      it 'returns early without creating a note' do
        allow(worker).to receive(:build_mandatory_fields_missing_feedback).with(missing_by_item).and_return('')
        expect(ticket).not_to receive(:notes)
        worker.send(:add_note, missing_by_item)
      end
    end
  end

  describe '#build_mandatory_fields_missing_feedback' do
    let(:catalog_item1) { double('CatalogItem', name: 'Item One') }
    let(:catalog_item2) { double('CatalogItem', name: 'Item <script>alert("xss")</script>') }
    let(:field1) { double('Field', label: 'Field One') }
    let(:field2) { double('Field', label: 'Field Two') }
    let(:field_with_html) { double('Field', label: 'Field <b>HTML</b>') }

    before do
      allow(I18n).to receive(:t).with('module_names.service_item').and_return('service item')
      allow(I18n).to receive(:t).with('module_names.service_request').and_return('service request')
      allow(I18n).to receive(:t).with('service_item').and_return('service item')
      allow(I18n).to receive(:t).with('service_request').and_return('service request')
      allow(I18n).to receive(:t).with('journey_activities.flexible_mode_note_header').and_return('The requester didn\'t share some details:')
      allow(I18n).to receive(:t).with('journey_activities.flexible_mode_note_footer', any_args).and_return('To fulfil this service request accurately, reach out to the requester.')
      allow(I18n).to receive(:t).with('journey_activities.flexible_mode_note_item', any_args).and_call_original
    end

    context 'with single item and single field' do
      it 'builds correct HTML feedback' do
        missing_by_item = { 1 => { catalog_item: catalog_item1, fields: [field1] } }
        result = worker.send(:build_mandatory_fields_missing_feedback, missing_by_item)
        expect(result).to include('<p>The requester didn\'t share some details:</p>')
        expect(result).to include('<ul>')
        expect(result).to include('<b>Item One</b>')
        expect(result).to include('"Field One"')
        expect(result).to include('</ul>')
        expect(result).to include('<p>To fulfil this service request accurately, reach out to the requester.</p>')
      end
    end

    context 'with multiple items and fields' do
      it 'builds feedback with multiple list items' do
        missing_by_item = {
          1 => { catalog_item: catalog_item1, fields: [field1, field2] },
          2 => { catalog_item: catalog_item2, fields: [field_with_html] }
        }
        result = worker.send(:build_mandatory_fields_missing_feedback, missing_by_item)
        expect(result).to include('<li>')
        expect(result).to include('"Field One", "Field Two"')
        expect(result.scan(/<li>/).count).to eq(2)
      end
    end

    context 'with HTML in item name and field label' do
      it 'escapes HTML to prevent XSS' do
        missing_by_item = { 2 => { catalog_item: catalog_item2, fields: [field_with_html] } }
        result = worker.send(:build_mandatory_fields_missing_feedback, missing_by_item)
        expect(result).to include('Item &lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt;')
        expect(result).to include('Field &lt;b&gt;HTML&lt;/b&gt;')
        expect(result).not_to include('<script>')
      end
    end
  end

  describe '#missing_mandatory_fields' do
    let(:required_field) { double('Field', name: 'cf_required', label: 'Required Field', required: true, formula_field?: false, nested_field?: false) }
    let(:optional_field) { double('Field', name: 'cf_optional', label: 'Optional Field', required: false, formula_field?: false, nested_field?: false) }
    let(:formula_field) { double('Field', name: 'cf_formula', label: 'Formula Field', required: true, formula_field?: true, nested_field?: false) }
    let(:nested_field) { double('Field', name: 'cf_nested', label: 'Nested Field', required: true, formula_field?: false, nested_field?: true) }
    let(:catalog_item) do
      double('CatalogItem',
        non_content_visible_fields: [required_field, optional_field, formula_field, nested_field]
      )
    end

    context 'when required field is missing' do
      it 'includes the field in missing array' do
        custom_fields = {}
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).to include(required_field)
        expect(result).not_to include(optional_field)
      end
    end

    context 'when required field has value' do
      it 'does not include the field in missing array' do
        custom_fields = { 'cf_required' => 'value' }
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).not_to include(required_field)
      end
    end

    context 'when required field has zero value' do
      it 'does not include the field in missing array' do
        custom_fields = { 'cf_required' => 0 }
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).not_to include(required_field)
      end
    end

    context 'when field is formula field' do
      it 'skips formula fields' do
        custom_fields = {}
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).not_to include(formula_field)
      end
    end

    context 'when field is nested field' do
      it 'skips nested fields' do
        custom_fields = {}
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).not_to include(nested_field)
      end
    end

    context 'when custom_fields uses symbol keys' do
      it 'finds field value with symbol key' do
        custom_fields = { cf_required: 'value' }
        result = worker.send(:missing_mandatory_fields, catalog_item, custom_fields)
        expect(result).not_to include(required_field)
      end
    end
  end

  describe '#should_associate_service_items?' do
    context 'when items are present and service catalog is enabled' do
      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
        # Set up instance variables as they would be set in perform
        worker.instance_variable_set(:@items, service_items)
      end

      it 'returns true' do
        expect(worker.send(:should_associate_service_items?)).to be true
      end

      it 'does not log info message when items are present' do
        expect(Rails.logger).not_to receive(:info).with('No service_items provided, skipping association')
        worker.send(:should_associate_service_items?)
      end
    end

    context 'when items are not present' do
      let(:worker_args) { { ticket_id: ticket.id, service_items: [], source_entity_id: source_id } }

      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
        # Set up instance variables with empty items
        worker.instance_variable_set(:@items, [])
      end

      it 'returns false' do
        expect(worker.send(:should_associate_service_items?)).to be false
      end

      it 'logs info message when items are not present' do
        expect(Rails.logger).to receive(:info).with('No service_items provided, skipping association')
        worker.send(:should_associate_service_items?)
      end
    end

    context 'when service catalog is disabled' do
      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(false)
        # Set up instance variables even if service catalog is disabled
        worker.instance_variable_set(:@items, service_items)
      end

      it 'returns false' do
        expect(worker.send(:should_associate_service_items?)).to be false
      end
    end
  end

  describe '#find_ticket' do
    let(:scoper) { double('Scoper') }

    before do
      allow(worker).to receive(:scoper).and_return(scoper)
      allow(scoper).to receive(:find_by).with(id: ticket.id).and_return(ticket)
    end

    it 'calls scoper.find_by with correct id' do
      expect(scoper).to receive(:find_by).with(id: ticket.id)
      worker.send(:find_ticket, ticket.id)
    end

    it 'returns the found ticket' do
      expect(worker.send(:find_ticket, ticket.id)).to eq(ticket)
    end
  end

  describe '#scoper' do
    it 'returns Account.current.tickets' do
      expect(Account.current).to receive(:tickets)
      worker.send(:scoper)
    end
  end

  describe '#catalog_scoper' do
    it 'returns Account.current.catalog_items.active.visible' do
      catalog_items = double('CatalogItems')
      active_items = double('ActiveItems')
      visible_items = double('VisibleItems')

      allow(Account.current).to receive(:catalog_items).and_return(catalog_items)
      allow(catalog_items).to receive(:active).and_return(active_items)
      allow(active_items).to receive(:visible).and_return(visible_items)

      expect(worker.send(:catalog_scoper)).to eq(visible_items)
    end
  end

  describe '#associate_items_to_ticket' do
    let(:requested_item) { double('RequestedItem') }
    let(:requested_item_value) { double('RequestedItemValue') }

    before do
      # Set up instance variables as they would be set in perform
      worker.instance_variable_set(:@ticket, ticket)
      worker.instance_variable_set(:@items, service_items)
      worker.instance_variable_set(:@catalog_items, { 1 => catalog_item })

      allow(ticket).to receive(:requested_catalog_items).and_return(double('Collection', build: requested_item))
      allow(requested_item).to receive(:build_requested_item_value).and_return(requested_item_value)
      allow(requested_item).to receive(:requested_item_value_attributes=)
      allow(requested_item_value).to receive(:skip_tz_conv=)
      allow(requested_item).to receive(:quantity=)
      allow(requested_item).to receive(:quantity).and_return(1)
      allow(requested_item).to receive(:item).and_return(catalog_item)
      allow(requested_item).to receive(:catalog_item=)
      allow(ticket).to receive(:save_ticket!)
      allow(worker).to receive(:catalog_scoper).and_return({ 1 => catalog_item })
      allow(worker).to receive(:enrich_requested_item_value_attributes).and_return({})
    end

    it 'builds requested items for each service item' do
      expect(ticket).to receive(:requested_catalog_items).and_return(double('Collection', build: requested_item))
      worker.send(:associate_items_to_ticket)
    end

    it 'calls save_ticket! on the ticket' do
      expect(ticket).to receive(:save_ticket!)
      worker.send(:associate_items_to_ticket)
    end
  end

  describe '#build_requested_item' do
    let(:catalog_item) { double('CatalogItem', display_id: 1) }
    let(:item) { { 'id' => 1, 'quantity' => 2 } }
    let(:requested_item) { double('RequestedItem') }

    before do
      # Set up instance variables as they would be set in perform
      worker.instance_variable_set(:@ticket, ticket)

      allow(ticket).to receive(:requested_catalog_items).and_return(double('Collection', build: requested_item))
      allow(requested_item).to receive(:quantity=)
      allow(requested_item).to receive(:catalog_item=)
      allow(worker).to receive(:assign_custom_fields)
    end

    it 'builds a requested catalog item' do
      expect(ticket).to receive(:requested_catalog_items).and_return(double('Collection', build: requested_item))
      worker.send(:build_requested_item, catalog_item, item)
    end

    it 'sets the quantity' do
      expect(requested_item).to receive(:quantity=).with(2)
      worker.send(:build_requested_item, catalog_item, item)
    end
  end

  describe '#assign_custom_fields' do
    let(:req_item) { double('RequestedItem') }
    let(:req_item_value) { double('RequestedItemValue') }
    let(:catalog_item) { double('Catalog::Item') }
    let(:custom_fields) { { 'field1' => 'value1' } }
    let(:enriched_attrs) { { 'field1' => 'value1' } }

    before do
      allow(req_item).to receive(:build_requested_item_value).and_return(req_item_value)
      allow(req_item_value).to receive(:skip_tz_conv=)
      allow(req_item).to receive(:requested_item_value_attributes=)
      allow(req_item).to receive(:item).and_return(catalog_item)
      allow(worker).to receive(:enrich_requested_item_value_attributes).with(catalog_item, custom_fields).and_return(enriched_attrs)
    end

    it 'builds requested item value' do
      expect(req_item).to receive(:build_requested_item_value).and_return(req_item_value)
      worker.send(:assign_custom_fields, req_item, custom_fields)
    end

    it 'sets skip_tz_conv to true' do
      expect(req_item_value).to receive(:skip_tz_conv=).with(true)
      worker.send(:assign_custom_fields, req_item, custom_fields)
    end

    it 'assigns enriched attributes (formula fields merged via enrich)' do
      expect(req_item).to receive(:requested_item_value_attributes=).with(enriched_attrs)
      worker.send(:assign_custom_fields, req_item, custom_fields)
    end

    it 'calls enrich_requested_item_value_attributes with catalog item and raw custom_fields' do
      expect(worker).to receive(:enrich_requested_item_value_attributes).with(catalog_item, custom_fields).and_return(enriched_attrs)
      worker.send(:assign_custom_fields, req_item, custom_fields)
    end
  end

  describe '#enrich_requested_item_value_attributes' do
    let(:catalog_item) { double('Catalog::Item', multi_select_fields_for_api: {}) }
    let(:custom_fields) { { 'cf_text' => 'x' } }
    let(:enriched_attrs) { { 'cf_text' => 'x' } }

    before do
      allow(ParamsHelper).to receive(:convert_values_to_ids) { |_item, field_attrs| field_attrs }
      allow(worker).to receive(:combine_date_time_params_for_formula)
      allow(FormService::Formula::FieldHandler).to receive(:call)
    end

    it 'runs FieldHandler with catalog adapter' do
      adapter = instance_double(FormService::Formula::Adapters::CatalogItemAdapter)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).with(catalog_item).and_return(adapter)
      expect(FormService::Formula::FieldHandler).to receive(:call).with(adapter: adapter, attributes: enriched_attrs)

      worker.send(:enrich_requested_item_value_attributes, catalog_item, custom_fields)
    end

    it 'returns empty hash when custom_fields is blank' do
      expect(worker.send(:enrich_requested_item_value_attributes, catalog_item, nil)).to eq({})
      expect(worker.send(:enrich_requested_item_value_attributes, catalog_item, {})).to eq({})
    end

    it 'converts each non-multi-select field via ParamsHelper.convert_values_to_ids' do
      expect(ParamsHelper).to receive(:convert_values_to_ids).with(catalog_item, enriched_attrs).once

      worker.send(:enrich_requested_item_value_attributes, catalog_item, custom_fields)
    end

    it 'keeps multi-select choice UUIDs out of convert_values_to_ids' do
      ms_field = 'msf_ri_01'
      uuids = %w[48736178-1111-1111-1111-111111111111 077fa685-2222-2222-2222-222222222222]
      catalog_item = double('Catalog::Item', multi_select_fields_for_api: { ms_field => double('field') })
      fields = { ms_field => uuids, 'cf_text' => 'x' }
      allow(worker).to receive(:combine_date_time_params_for_formula)
      allow(FormService::Formula::FieldHandler).to receive(:call)
      expect(ParamsHelper).to receive(:convert_values_to_ids).once.with(catalog_item, { 'cf_text' => 'x' }).and_return({ 'cf_text' => 'x' })

      result = worker.send(:enrich_requested_item_value_attributes, catalog_item, fields)

      expect(result[ms_field]).to eq(uuids)
    end

    it 'skips multi-select in the loop and writes back converted non-multi-select values' do
      ms_field = 'mdd_1790000796'
      catalog_item = double('Catalog::Item', multi_select_fields_for_api: { ms_field => double('field') })
      fields = { ms_field => %w[uuid-1 uuid-2], 'cf_dropdown' => 'Option A' }

      allow(worker).to receive(:combine_date_time_params_for_formula)
      allow(FormService::Formula::FieldHandler).to receive(:call)
      expect(ParamsHelper).to receive(:convert_values_to_ids)
        .with(catalog_item, { 'cf_dropdown' => 'Option A' })
        .once do |_item, field_attrs|
          field_attrs['cf_dropdown'] = 99
          field_attrs
        end

      result = worker.send(:enrich_requested_item_value_attributes, catalog_item, fields)

      expect(result[ms_field]).to eq(%w[uuid-1 uuid-2])
      expect(result['cf_dropdown']).to eq(99)
    end
  end

  describe '#handle_error' do
    let(:error) { StandardError.new('Test error') }

    before do
      # Set up instance variables as they would be set in perform
      worker.instance_variable_set(:@ticket, ticket)
    end

    it 'calls NewRelic::Agent.notice_error' do
      expect(NewRelic::Agent).to receive(:notice_error).with(error)
      expect { worker.send(:handle_error, error) }.to raise_error(StandardError)
    end

    it 'logs the error' do
      expect(Rails.logger).to receive(:error).with('Error while associating service catalog items to ticket id: 123 Exception: StandardError Message: Test error')
      expect { worker.send(:handle_error, error) }.to raise_error(StandardError)
    end

    it 'raises the error' do
      expect { worker.send(:handle_error, error) }.to raise_error(StandardError, 'Test error')
    end
  end

  describe '#perform - actual execution coverage' do
    let(:scoper) { double('Scoper') }
    let(:catalog_scoper) { double('CatalogScoper') }

    before do
      allow(worker).to receive(:scoper).and_return(scoper)
      allow(worker).to receive(:catalog_scoper).and_return(catalog_scoper)
      allow(scoper).to receive(:find_by).with(id: ticket.id).and_return(ticket)
      allow(catalog_scoper).to receive(:index_by).and_return({ 1 => catalog_item })
    end

    context 'when source_entity_id is provided' do
      let(:worker_args_with_source) do
        {
          ticket_id: ticket.id,
          items: [],
          source_entity_id: 789
        }
      end

      before do
        # Mock the journey association methods
        allow(worker).to receive(:should_associate_request?).and_return(true)
        allow(worker).to receive(:associate_request)
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(false)
      end

      it 'assigns source_entity_id from args to instance variable (line 13)' do
        # Let the perform method run and check that @source_entity_id gets assigned
        worker.perform(worker_args_with_source)

        # Check that the instance variable was assigned correctly
        expect(worker.instance_variable_get(:@source_entity_id)).to eq(789)
      end

      it 'calls associate_request with ticket and source_entity_id when conditions are met (line 18)' do
        expect(worker).to receive(:associate_request).with(ticket, 789)
        worker.perform(worker_args_with_source)
      end
    end

    context 'when service_items are provided' do
      let(:worker_args_with_items) do
        {
          ticket_id: ticket.id,
          items: service_items,
          source_entity_id: nil
        }
      end

      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
      end
    end

    context 'when both service_items and source_entity_id are provided' do
      let(:worker_args_both) do
        {
          ticket_id: ticket.id,
          items: service_items,
          source_entity_id: 456
        }
      end

      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
        allow(worker).to receive(:should_associate_request?).and_return(true)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end
    end

    context 'when neither association should happen' do
      let(:worker_args_neither) do
        {
          ticket_id: ticket.id,
          items: [],
          source_entity_id: nil
        }
      end

      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(false)
        allow(worker).to receive(:should_associate_request?).and_return(false)
        allow(worker).to receive(:associate_items_to_ticket)
        allow(worker).to receive(:associate_request)
      end

      it 'does not call either association method but still assigns source_entity_id' do
        expect(worker).not_to receive(:associate_items_to_ticket)
        expect(worker).not_to receive(:associate_request)

        worker.perform(worker_args_neither)

        expect(worker.instance_variable_get(:@source_entity_id)).to be_nil
      end
    end

    context 'when items are present but catalog item not found' do
      let(:worker_args_missing_catalog) do
        {
          ticket_id: ticket.id,
          items: [{ 'id' => 999, 'quantity' => 1, 'custom_fields' => {} }],
          source_entity_id: nil
        }
      end

      before do
        allow(Account.current).to receive(:service_catalog_enabled?).and_return(true)
        allow(catalog_scoper).to receive(:index_by).and_return({ 1 => catalog_item })
        allow(ticket).to receive(:save_ticket!)
        allow(worker).to receive(:should_associate_request?).and_return(false)
      end
    end
  end
end
