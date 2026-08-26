# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../../../document_generator/spec/document_generator_helper.rb'

RSpec.describe Catalog::RequestedItem, type: :model do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper
  include Itil::BoLegoHelper
  include NoteHelper
  include DocumentGeneratorHelper
  include AttachmentHelper

  before_all do
    @category = create_service_category
    @service_request = get_ticket(create_service_request)
  end

  context 'MultiLingual' do
    context '#get_ri_field_details_activities' do
      let(:item) { create_service_item_with_custom_text_field(@category.id) }
      let(:requested_item) { create_catalog_requested_item(@service_request.id, item.id, 1) }

      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:sandbox).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      it 'adds _formula flag when field is a formula field' do
        item_with_formula = create_service_item_with_formula_field(@category.id)
        formula_field = item_with_formula.flat_fields.find(&:formula_field?)
        requested_item.item_id = item_with_formula.id
        requested_item.save!

        values = {}
        result = requested_item.send(:get_ri_field_details_activities, formula_field, values)

        expect(result[formula_field.multilingual_display_name]).to have_key(::Enrichment::Constant::FORMULA_FIELD_FLAG)
        expect(result[formula_field.multilingual_display_name][::Enrichment::Constant::FORMULA_FIELD_FLAG]).to be true
      end

      it 'does not add _formula flag when field is not a formula field' do
        text_field = item.flat_fields.first
        expect(text_field).not_to be_nil, 'Item should have at least one field'

        requested_item.build_requested_item_value unless requested_item.requested_item_value
        requested_item.requested_item_value.send("#{text_field.column_name}=", 'test value')
        requested_item.requested_item_value.save!

        values = {}
        result = requested_item.send(:get_ri_field_details_activities, text_field, values)

        expect(result[text_field.multilingual_display_name]).not_to have_key(::Enrichment::Constant::FORMULA_FIELD_FLAG)
      end

      context 'attachment field' do
        let(:item_with_attach) { create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3) }
        let(:attachment_field) { item_with_attach.flat_fields.find(&:attachment_field?) }

        it 'uses payload value when raw_change has attachment payload with symbol keys' do
          requested_item.item_id = item_with_attach.id
          requested_item.save!
          raw_change = [[], { value: [{ name: 'file.pdf' }], added: ['file.pdf'] }]
          values = {}
          result = requested_item.send(:get_ri_field_details_activities, attachment_field, values, :value_as_str, raw_change)
          expect(result[attachment_field.multilingual_display_name][:value]).to eq([{ name: 'file.pdf' }])
        end

        it 'falls back to fetch_ri_value when raw_change is nil' do
          requested_item.item_id = item_with_attach.id
          requested_item.save!
          values = {}
          result = requested_item.send(:get_ri_field_details_activities, attachment_field, values, :value_as_str, nil)
          expect(result[attachment_field.multilingual_display_name]).to include(:label, :type, :value)
          expect(result[attachment_field.multilingual_display_name][:value]).to eq([]).or be_a(Array)
        end
      end
    end

    describe '#custom_fields_va_hash' do
      it 'includes attachment fields with value as links (attachment_data_as_links)' do
        item_with_attach = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
        requested_item = create_catalog_requested_item(@service_request.id, item_with_attach.id, 1)
        attachment_field = item_with_attach.flat_fields.find(&:attachment_field?)

        result = requested_item.custom_fields_va_hash

        expect(result).to be_an(Array)
        attach_entry = result.find { |h| h[:name] == attachment_field.name }
        expect(attach_entry).to be_present
        expect(attach_entry[:column]).to eq(attachment_field.column_name)
        # value is links (String or nil from attachment_data_as_links), not attachment_data Array
        expect(attach_entry[:value]).to be_nil.or be_a(String)
      end
    end

    describe 'private helpers for activity payload' do
      let(:requested_item) { create_catalog_requested_item(@service_request.id, create_service_item_with_custom_text_field(@category.id).id, 1) }

      describe '#custom_fields_change_for_column' do
        it 'returns value when column_name matches hash key type (symbol)' do
          custom_fields = { attachment_ri_column: [:old, :new] }
          expect(requested_item.send(:custom_fields_change_for_column, custom_fields, :attachment_ri_column)).to eq([:old, :new])
        end
      end

      describe '#attachment_payload_value' do
        it 'returns value when payload has symbol key :value' do
          raw = [[], { value: [1, 2], added: ['a'] }]
          expect(requested_item.send(:attachment_payload_value, raw)).to eq([1, 2])
        end

        it 'returns nil when payload has only string key "value" (caller must provide symbol key)' do
          raw = [[], { 'value' => [1, 2], 'added' => ['a'] }]
          expect(requested_item.send(:attachment_payload_value, raw)).to be_nil
        end

        it 'returns nil when raw_change is not array' do
          expect(requested_item.send(:attachment_payload_value, nil)).to be_nil
          expect(requested_item.send(:attachment_payload_value, {})).to be_nil
        end

        it 'returns nil when second element is not a hash with value' do
          expect(requested_item.send(:attachment_payload_value, %w[old new])).to be_nil
        end
      end

      # Date-only values for VA hash / activity payloads are handled in #field_hash_value
      # (there is no separate #field_hash_value_date; it was merged into field_hash_value).
      describe '#field_hash_value for date-only fields' do
        it 'returns nil when requested_item_value is nil' do
          date_field = double('field', column_name: 'date_ri_01', formula_field?: false, multi_select_dropdown?: false,
                                multi_lookup_field?: false, is_date_only?: true, lookup_field?: false,
                                rich_text_field?: false, attachment_field?: false)
          allow(requested_item).to receive(:requested_item_value).and_return(nil)
          expect(requested_item.send(:field_hash_value, date_field, {})).to be_nil
        end

        it 'returns date when requested_item_value has a date value' do
          item = create_service_item_with_custom_date_only_field(@category.id)
          ri = create_catalog_requested_item(@service_request.id, item.id, 1)
          date_field = item.flat_fields.first
          ri.requested_item_value_attributes = { date_field.name => '2024-06-15' }
          ri.save!
          expect(ri.send(:field_hash_value, date_field, {})).to eq(Date.parse('2024-06-15'))
        end
      end
    end
  end

  describe '#collect_model_changes' do
    context 'when field attachments changed and itsm_sr_new_fields is enabled' do
      it 'sends only newly added attachments in value when field_attachments_central_changes has added_attachment_hashes' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        riv = requested_item.build_requested_item_value
        riv.requested_item_id = requested_item.id
        riv.save!
        att = build_fixture_attachment('/image33kb.jpg', :attachments)
        att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
        att.update_column(:content_file_name, 'newly_added.pdf')
        only_added_rendered = [{ id: att.id, name: 'newly_added.pdf', size: att.content_file_size }]
        requested_item.instance_variable_set('@model_changes', {})
        requested_item.field_attachments_central_changes[field.column_name] = { added_attachment_hashes: only_added_rendered }
        requested_item.send(:collect_model_changes)
        model_changes = requested_item.instance_variable_get('@model_changes')
        cf = model_changes[:custom_fields] || {}
        payload = cf[field.column_name]&.dig(1) || cf[field.column_name.to_sym]&.dig(1)
        expect(payload).to be_present, "expected custom_fields to have attachment payload for #{field.column_name.inspect}, keys: #{cf.keys.inspect}"
        expect(payload[:value]).to eq(only_added_rendered)
        expect(payload[:added]).to eq(['newly_added.pdf'])
      end

      it 'when field_attachments_central_changes has no added_attachment_hashes (e.g. deassociate only) sends empty value and no :added key' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        riv = requested_item.build_requested_item_value
        riv.requested_item_id = requested_item.id
        riv.save!
        requested_item.instance_variable_set('@model_changes', {})
        requested_item.field_attachments_central_changes[field.column_name] = {}
        requested_item.send(:collect_model_changes)
        model_changes = requested_item.instance_variable_get('@model_changes')
        cf = model_changes[:custom_fields] || {}
        payload = cf[field.column_name]&.dig(1) || cf[field.column_name.to_sym]&.dig(1)
        expect(payload).to be_present
        expect(payload[:value]).to eq([])
        expect(payload).not_to have_key(:added)
      end

      it 'when change_info is not a Hash (defensive else branch) uses empty value_hashes' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        riv = requested_item.build_requested_item_value
        riv.requested_item_id = requested_item.id
        riv.save!
        requested_item.instance_variable_set('@model_changes', {})
        requested_item.field_attachments_central_changes[field.column_name] = nil
        requested_item.send(:collect_model_changes)
        model_changes = requested_item.instance_variable_get('@model_changes')
        cf = model_changes[:custom_fields] || {}
        payload = cf[field.column_name]&.dig(1) || cf[field.column_name.to_sym]&.dig(1)
        expect(payload).to be_present
        expect(payload[:value]).to eq([])
        expect(payload).not_to have_key(:added)
      end
    end
  end

  describe '#set_attachment_field_value' do
    it 'does not set field_attachments_central_changes when associated attachments yield blank added_names' do
      requested_item = described_class.new
      field = double('Field', name: 'cf_att', column_name: 'attachment_ri_05')
      attributes = { 'cf_att' => '1' }

      field_attachments_rel = double('FieldAttachmentsRel')
      allow(requested_item).to receive(:field_attachments).and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:where).with(parent_type: 'attachment_ri_05').and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:ids).and_return([])
      allow(field_attachments_rel).to receive(:<<)

      att = double('Attachment')
      expect(att).to receive(:parent_type=).with('attachment_ri_05')
      expect(att).to receive(:attachable=).with(requested_item)

      attachments_rel = double('AttachmentsRel')
      to_associate_rel = double('ToAssociateRel')
      allow(Account).to receive(:current).and_return(double(attachments: attachments_rel))
      allow(attachments_rel).to receive(:where).with(id: [1]).and_return(to_associate_rel)
      allow(to_associate_rel).to receive(:to_a).and_return([att])
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_hash).with([att], view: :custom_attachment_field_changes).and_return([])

      requested_item.send(:set_attachment_field_value, field, attributes)

      expect(requested_item.field_attachments_central_changes[field.column_name]).to be_nil
    end
  end
end
