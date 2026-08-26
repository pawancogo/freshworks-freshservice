# frozen_string_literal: true

require 'spec_helper'
require './spec/lib/activities_log/transformers/ticket_activities_helper.rb'
require './spec/lib/activities_log/transformers/activities_helper.rb'

describe ActivitiesLog::Transformers::TicketTransformer, type: :unit do
  include ActivitiesLog::Transformers::TicketActivitiesHelper
  include ActivitiesLog::Transformers::ActivitiesHelper
  include GroupHelper
  include AutomationsHelper
  include TicketHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  describe 'requested_item activities (attachment, RTE, formula, format_attachment_field_value)' do
    it 'populate_attachment_activity returns attachment_removed_from_field when removed and field_label present' do
      transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
      result = transformer.send(:populate_attachment_activity, { removed: { name: 'file.pdf' }, field_label: 'Attach_One' })
      expect(result).to eq(I18n.t('ticket_activities.attachment_removed_from_field', content: '<b>file.pdf</b>', field_label: 'Attach_One'))
    end

    it 'should transform requested item update with custom_fields attachment field (new payload: value = only added attachments)' do
      changes = requested_item_update_changes.merge(requested_item_attachment_field_changes)
      response = construct_requested_item_activity_response(changes, 'update')
      expected_attachment_line = I18n.t('ticket_activities.attachment_field_added', content: '<b>file.pdf</b> and <b>doc.pdf</b>', field_label: 'Attachments')
      transformed?(response, 'updated item <b>test</b>', [expected_attachment_line])
    end

    it 'should transform requested item update with custom_fields attachment field with single added attachment in value' do
      changes = requested_item_update_changes.merge(requested_item_attachment_field_changes([{ 'name' => 'new_file.pdf' }]))
      response = construct_requested_item_activity_response(changes, 'update')
      expected_attachment_line = I18n.t('ticket_activities.attachment_field_added', content: '<b>new_file.pdf</b>', field_label: 'Attachments')
      transformed?(response, 'updated item <b>test</b>', [expected_attachment_line])
    end

    it 'should transform requested item update with custom_fields attachment field when value is blank (shows NONE)' do
      changes = requested_item_update_changes.merge(requested_item_attachment_field_changes([]))
      response = construct_requested_item_activity_response(changes, 'update')
      expected_attachment_line = I18n.t('ticket_activities.attachment_field_added', content: '<b>none</b>', field_label: 'Attachments')
      transformed?(response, 'updated item <b>test</b>', [expected_attachment_line])
    end

    describe '#format_attachment_field_value' do
      it 'returns link when hash has id (att["id"] or att[:id])' do
        transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
        result = transformer.send(:format_attachment_field_value, [{ 'id' => 42, 'name' => 'file.pdf' }])
        expect(result).to include('<a ', 'file.pdf</a>', '42')
      end

      it 'returns bold name when hash has no id (string key att["name"])' do
        transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
        result = transformer.send(:format_attachment_field_value, [{ 'name' => 'file.pdf' }])
        expect(result).to eq('<b>file.pdf</b>')
      end

      it 'returns bold name when hash has no id (payload uses string keys after JSON)' do
        transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
        result = transformer.send(:format_attachment_field_value, [{ 'name' => 'doc.pdf' }])
        expect(result).to eq('<b>doc.pdf</b>')
      end

      it 'skips non-Hash elements and returns bold names for hashes without id' do
        transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
        result = transformer.send(:format_attachment_field_value, [{ 'name' => 'a.pdf' }, 'not_a_hash', { 'name' => 'b.pdf' }])
        expect(result).to eq('<b>a.pdf</b> and <b>b.pdf</b>')
      end

      it 'returns NONE when all elements have no name (names blank, else branch of to_sentence || NONE)' do
        transformer = ActivitiesLog::Transformers::TicketTransformer.new([])
        result = transformer.send(:format_attachment_field_value, [{}, { 'id' => 1 }, { 'name' => nil }])
        expect(result).to eq(Enrichment::Constant::NONE)
      end
    end

    context 'new field types (RTE, Formula, Attachment)' do
      it 'should transform requested item create with RTE, Formula, and normal text fields' do
        changes = {
          'name' => ['*', 'Activity New Fields']
        }.merge(requested_item_new_field_types_changes)

        response = construct_requested_item_activity_response(changes, 'create')
        transformed = activity_transformer.new(response).transform

        expect(transformed).not_to be_empty
        expect(transformed.first[:content]).to include('added item <b>Activity New Fields</b>')

        sub_contents = transformed.first[:sub_contents]
        expect(sub_contents).to be_present
        expect(sub_contents).to be_an(Array)

        regular_fields_string = sub_contents.first
        expect(regular_fields_string).to be_a(String)

        expect(regular_fields_string).to include('set Text One as <b>Vishnu </b>')
        expect(regular_fields_string).to include('set Text Two as <b>Das</b>')
        expect(regular_fields_string).to include('Modified <b>Rte One</b>')

        expect(sub_contents.length).to be >= 2
        formula_field_string = sub_contents[1]
        expect(formula_field_string).to include('System set Formula One as <b>Vishnu Das</b>')
        expect(formula_field_string).to include('based on the configured formula')
      end

      it 'should transform requested item update with RTE field showing only Modified' do
        changes = {
          'name' => ['*', 'Activity New Fields']
        }.merge(requested_item_rte_field_changes)

        response = construct_requested_item_activity_response(changes, 'update')
        transformed = activity_transformer.new(response).transform

        expect(transformed).not_to be_empty
        sub_contents = transformed.first[:sub_contents]
        custom_fields_string = sub_contents.first

        expect(custom_fields_string).to include('Modified <b>Rte One</b>')
        expect(custom_fields_string).not_to include('modified field')
      end

      it 'should transform requested item update with formula field showing System prefix' do
        changes = {
          'name' => ['*', 'Activity New Fields']
        }.merge(requested_item_formula_field_changes)

        response = construct_requested_item_activity_response(changes, 'update')
        transformed = activity_transformer.new(response).transform

        expect(transformed).not_to be_empty
        sub_contents = transformed.first[:sub_contents]

        formula_field_string = sub_contents.first
        expect(formula_field_string).to include('System set Formula One as <b>Vishnu Das</b>')
        expect(formula_field_string).to include('based on the configured formula')
      end

      it 'should transform requested item with multiple formula fields' do
        changes = {
          'name' => ['*', 'Activity New Fields']
        }.merge(requested_item_multiple_formula_fields_changes)

        response = construct_requested_item_activity_response(changes, 'update')
        transformed = activity_transformer.new(response).transform

        expect(transformed).not_to be_empty
        sub_contents = transformed.first[:sub_contents]

        expect(sub_contents.length).to be >= 2
        expect(sub_contents[0]).to include('System set Formula One as <b>Vishnu Das</b>')
        expect(sub_contents[0]).to include('based on the configured formula')
        expect(sub_contents[1]).to include('System set Formula Two as <b>123.45</b>')
        expect(sub_contents[1]).to include('based on the configured formula')
      end
    end
  end
end
