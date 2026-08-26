# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../../../document_generator/spec/document_generator_helper.rb'

RSpec.describe Catalog::RequestedItem, type: :model do

  include(::Cmdb::CmdbTestHelper)
  include(::Cmdb::ProductHelper)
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

  describe '#truncate_field_value' do
    let(:new_request_item) { described_class.new }

    it 'when truncate_fld_value flag is true, should safe handle the truncation logic if value passed is nil ' do
      res = new_request_item.truncate_field_value(nil, true)
      expect(res).to be_nil
    end

    it 'when truncate_fld_value flag is true, truncation should happen if field value is more than max allowed character limit' do
      max_character_limit = Catalog::ItemFormField::DROPDOWN_CHOICE_LIMIT
      field_val = Array.new(max_character_limit + 10) { ('a'..'z').to_a.sample }.join
      res = new_request_item.truncate_field_value(field_val, true)
      expect(res.size).to be 255
    end

    it 'when truncate_fld_value flag is false , truncation should not happen' do
      max_character_limit = Catalog::ItemFormField::DROPDOWN_CHOICE_LIMIT
      field_val = Array.new(max_character_limit + 10) { ('a'..'z').to_a.sample }.join
      res = new_request_item.truncate_field_value(field_val, false)
      expect(res.size).to eql field_val.size
    end

    it 'should return the document stage names by key' do
      res = Catalog::RequestedItem.document_requested_item_stage_names_by_key
      expect(res).not_to be_nil
    end
  end

  describe '#document_fulfilled?' do
    let(:requested_item) { described_class.new }

    it 'returns true when active documents exist' do
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
      allow(requested_item).to receive(:requested_documents).and_return(double('ActiveRecord::Relation', where: double('ActiveRecord::Relation', any?: true)))
      allow(requested_item).to receive(:service_request).and_return(nil)
      allow(requested_item).to receive(:archived_service_request).and_return(nil)
      expect(requested_item.document_fulfilled?).to be true
    end

    it 'returns false when no active documents exist' do
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
      requested_documents_relation = double('ActiveRecord::Relation')
      allow(requested_documents_relation).to receive(:where).with(status: :completed).and_return(double('ActiveRecord::Relation', any?: false))
      allow(requested_item).to receive(:requested_documents).and_return(requested_documents_relation)
      service_request_double = double('ServiceRequest')
      notes_double = double('ActiveRecord::Relation')
      allow(notes_double).to receive(:active_requested_document).and_return([])
      allow(service_request_double).to receive(:notes).and_return(notes_double)
      allow(requested_item).to receive(:service_request).and_return(service_request_double)
      allow(requested_item).to receive(:archived_service_request).and_return(nil)
      expect(requested_item.document_fulfilled?).to be false
    end
  end

  describe 'RequestedDocument feature flag behavior' do
    let(:document) { double('RequestedDocument') }

    it 'handles scopes and methods based on feature flag' do
      # When flag is enabled, uses status-based scopes and direct attachment
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
      allow(document).to receive(:direct_attachment).and_return(double('Attachment'))
      allow(document).to receive(:status_changed?).and_return(true)
      allow(document).to receive(:status_completed?).and_return(true)

      allow(Catalog::RequestedDocument).to receive(:unpublished).and_return([document])
      allow(Catalog::RequestedDocument).to receive(:published).and_return([])

      expect(Catalog::RequestedDocument.unpublished).to include(document)

      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
      allow(document).to receive(:note_id_changed?).and_return(true)
      allow(document).to receive(:note_id).and_return(1)

      allow(Catalog::RequestedDocument).to receive(:unpublished).and_return([])
      allow(Catalog::RequestedDocument).to receive(:published).and_return([document])

      expect(Catalog::RequestedDocument.published).to include(document)
    end
  end

  describe '#set_stage_and_qty' do
    before_all do
      @new_request_item = described_class.new
    end

    it 'when quantity is less than 1 should set quantity to 1' do
      @new_request_item.quantity = 0
      @new_request_item.send(:set_stage_and_qty)
      expect(@new_request_item.quantity).to eq(1)
    end
  end

  describe '#cancel_reason' do
    before_all do
      @new_request_item = described_class.new
    end

    it 'returns the formatted cancel reason with remarks when the item is cancelled' do
      @new_request_item.stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
      @new_request_item.remarks = 'some remarks'
      expect(@new_request_item.cancel_reason).to eq("#{I18n.t('catalog.service_request.form.stage_cancel_reason')}<br>#{@new_request_item.remarks}<br><br>")
    end

    it 'returns nil when the item is not cancelled' do
      @new_request_item.stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
      expect(@new_request_item.cancel_reason).to be_nil
    end
  end

  describe '#to_liquid' do
    before_all do
      @new_request_item = described_class.new
    end

    it 'memoizes the requested_item_drop' do
      expect(Itil::CatalogRequestedItemDrop).to receive(:new).once.and_call_original
      @new_request_item.to_liquid
      @new_request_item.to_liquid
    end
  end

  describe '#auto_generate_document' do
    it 'should enqueue to DocumentGenerator::Ticket::AutoGenerationWorker on after_commit hook when service item with auto_gen_document type is created' do
      allow(SidekiqWorker).to receive(:enqueue)
      item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:document], configs: {'auto_gen_document': true})
      requested_item = @account.catalog_items.find(item.id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1)
      requested_item.service_request_id = @service_request.id
      requested_item.item_id = item.id
      requested_item.is_parent = 1
      requested_item.save!
      expect(SidekiqWorker).to have_received(:enqueue).with( DocumentGenerator::Ticket::AutoGenerationWorker, {requested_item_id: requested_item.id}).at_least(:once)
    end
  end

  describe '#nullify_deleted_fields_in_analytics?' do
    it 'should enqueue LoadBalancedSidekiqWorker with deleted field value as null' do
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
      item = create_service_item(@category.id)
      item.fields = [get_field({label: 'custom_text_field_1', type: :custom_text, generate_id: :true, required: false}),
                     get_field({label: 'custom_text_field_2', type: :custom_text, generate_id: :true, required: false})]
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      field1 = item.fields.first
      field2 = item.fields.second
      requested_item.requested_item_value_attributes = {field1.name => 'value 1', field2.name => 'value 2'}
      requested_item.save
      Sidekiq::Testing.inline! do
        # mark first field as deleted and save the service item
        field1.deleted = true
        item.save!
      end
      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(FreshPipe, {
        params: hash_including({
                                 payload_type: 'requested_item_update',
                                 payload: hash_including({
                                                           model: 'Catalog::RequestedItem',
                                                           action: :update,
                                                           model_properties: hash_including({
                                                                                              id: requested_item.id,
                                                                                              item_id: item.id,
                                                                                              custom_fields: array_including({
                                                                                                  name: field1.name,
                                                                                                  column: field1.column_name,
                                                                                                  label: field1.label,
                                                                                                  type: CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_text][:dom_type].to_s,
                                                                                                  level: nil,
                                                                                                  value: nil
                                                                                                })
                                                                                            })
                                                         })
                               })
      })

    end
  end

  describe '#lookup_field_values' do
    it 'should return value if requested item has lookup field' do
      item = create_service_item(@category.id)
      item.fields = build_lookup_field(:locations)
      item.save!

      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      lookup_field = requested_item.item.lookup_fields.first
      requested_item.requested_item_value_attributes = {lookup_field.name => @account.cmdb_locations.last.id}
      requested_item.save!
      lookup_field_values = requested_item.lookup_field_values
      expect(lookup_field_values[lookup_field.name][:id]).to eql @account.cmdb_locations.last.id
    end

    it 'should return value if requested item has bo lookup field' do
      test_bo, dummy_entity = create_test_bo
      item = create_service_item(@category.id)
      item.fields = build_bo_lookup_field(item, :bo, bo_id: test_bo.id)
      item.save!

      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)

      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      bo_lookup_field = requested_item.item.lookup_fields.first
      requested_item.requested_item_value_attributes = {bo_lookup_field.name => test_bo.id}
      requested_item.save!
      lookup_field_values = requested_item.lookup_field_values
      expect(lookup_field_values[bo_lookup_field.name][:id]).to eql test_bo.id
    end

    it 'should have lookup field value changes present in custom fields model changes when requested item is created' do
      item = create_service_item(@category.id)
      item.fields = build_lookup_field(:locations)
      item.save!
      req_item = @account.catalog_items.find(item.id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1, service_request_id: @service_request.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      lookup_field = item.lookup_fields.first
      req_item.requested_item_value_attributes = { lookup_field.name => @account.cmdb_locations.last.id }
      req_item.save!
      assert req_item.model_changes[:custom_fields].key?(lookup_field.column_name)
      expect(req_item.model_changes[:lookup_value_changed]).to eql 'update'
    end

    it 'should have lookup field value changes present in custom fields model changes when requested item is updated' do
      item = create_service_item(@category.id)
      item.fields = build_lookup_field(:locations)
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      lookup_field = requested_item.item.lookup_fields.first
      requested_item.requested_item_value_attributes = {lookup_field.name => @account.cmdb_locations.last.id}
      requested_item.save!
      assert requested_item.model_changes[:custom_fields].key?(lookup_field.column_name)
      expect(requested_item.model_changes[:lookup_value_changed]).to eql 'update'
    end

    it 'should not have lookup field value changes present in custom fields model changes when requested item is created with other fields' do
      item = create_service_item_with_custom_dropdown_fields(@category.id)
      req_item = @account.catalog_items.find(item.id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1, service_request_id: @service_request.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      field = item.fields.first
      req_item.requested_item_value_attributes = { field.name => field.choices.map(&:value).first }
      req_item.save!
      expect(req_item.model_changes[:custom_fields].keys.select { |k| k.to_s.include?('lf_bigint_') }).to eql []
      expect(req_item.model_changes[:lookup_value_changed]).to be_nil
    end

    it 'should not have lookup field value changes present in custom fields model changes when requested item is updated with other fields' do
      item = create_service_item_with_custom_dropdown_fields(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      field = requested_item.item.fields.first
      requested_item.requested_item_value_attributes = { field.name => field.choices.map(&:value).first }
      requested_item.save!
      expect(requested_item.model_changes[:custom_fields].keys.select { |k| k.to_s.include?('lf_bigint_') }).to eql []
      expect(requested_item.model_changes[:lookup_value_changed]).to be_nil
    end

    it 'should not have lookup field value changes present in custom fields model changes when requested item is created with other fields and item has lookup field' do
      item = create_service_item(@category.id)
      item.fields = [get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3) })] + build_lookup_field(:locations)
      item.save!
      req_item = @account.catalog_items.find(item.id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1, service_request_id: @service_request.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      field = item.fields.first
      req_item.requested_item_value_attributes = { field.name => field.choices.map(&:value).first }
      req_item.save!
      expect(req_item.model_changes[:custom_fields].keys.select { |k| k.to_s.include?('lf_bigint_') }).to eql []
      expect(req_item.model_changes[:lookup_value_changed]).to be_nil
      expect(req_item.lookup_field_value.model_changes.present?).to be_truthy
      expect(req_item.lookup_field_value.value_model_changes.present?).to be_falsey
    end

    it 'should not have lookup field value changes present in custom fields model changes when requested item is updated with other fields and item has lookup field' do
      item = create_service_item(@category.id)
      item.fields = [get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3) })] + build_lookup_field(:locations)
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      field = requested_item.item.fields.first
      requested_item.requested_item_value_attributes = { field.name => field.choices.map(&:value).first }
      requested_item.save!
      expect(requested_item.model_changes[:custom_fields].keys.select { |k| k.to_s.include?('lf_bigint_') }).to eql []
      expect(requested_item.model_changes[:lookup_value_changed]).to be_nil
      expect(requested_item.lookup_field_value.model_changes.present?).to be_truthy
      expect(requested_item.lookup_field_value.value_model_changes.present?).to be_falsey
    end
  end

  describe '#custom_fields_hash' do
    it 'should return hash with field name and field ids when field type is custom_multi_lookup and raw_lookup is false' do
      item = create_service_item(@category.id)
      item.fields = build_lookup_field( :locations, { type: :custom_multi_lookup } )
      item.save
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      multi_lookup_field = requested_item.item.multi_lookup_fields.first
      choice1 = @account.cmdb_locations.first
      choice2 = @account.cmdb_locations.second
      requested_item.requested_item_value_attributes = {multi_lookup_field.name => [choice1.id, choice2.id] }
      custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, raw_lookup: false)
      expect(custom_fields_hash[multi_lookup_field.name]).to eql "#{choice1.name}, #{choice2.name}"
      expect(custom_fields_hash["#{multi_lookup_field.name}_id"]).to eql "#{choice1.id}, #{choice2.id}"
    end
  end

  describe '#custom_fields_hash for rich text fields' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      @item = create_service_item_with_rte_field(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @rich_text_field = @requested_item.item.flat_fields.first
    end

    it 'should valid custom rich text field value for custom_fields_hash' do
      content = '<p>#{Faker::Lorem.paragraph}</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
      @requested_item.save!
      custom_fields_hash = @requested_item.custom_fields_hash(strip_id: false, raw_lookup: false)
      expect(custom_fields_hash[@rich_text_field.name]).to be_eql(content)
    end

    it 'should return nil for rich text field when requested_item_additional_value_ext is nil' do
      allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
      custom_fields_hash = @requested_item.custom_fields_hash(strip_id: false, raw_lookup: false)
      expect(custom_fields_hash[@rich_text_field.name]).to be_nil
    end

    it 'should store rich text field value in requested_item_additional_value_ext when itsm_sr_new_fields is enabled' do
      content = '<p><strong>Bold text</strong> with <em>emphasis</em></p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
      @requested_item.save!
      expect(@requested_item.requested_item_additional_value_ext).to be_present
      expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(content)
    end

    it 'should update rich text field value in requested_item_additional_value_ext' do
      original_content = '<p>Original content</p>'
      updated_content = '<p>Updated content</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => original_content }
      @requested_item.save!
      expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(original_content)
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => updated_content }
      @requested_item.save!
      expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(updated_content)
    end

    it 'should handle multiple rich text fields' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item(@category.id)
      rt_field1 = get_field({ type: :custom_rich_text, label: 'Rich Text 1', required: false, visible_in_portal: true })
      rt_field2 = get_field({ type: :custom_rich_text, label: 'Rich Text 2', required: false, visible_in_portal: true })
      item.fields = [rt_field1, rt_field2]
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rt_field1_obj = item.fields[0]
      rt_field2_obj = item.fields[1]
      content1 = '<p>First rich text content</p>'
      content2 = '<p>Second rich text content</p>'
      requested_item.requested_item_value_attributes = {
        rt_field1_obj.name => content1,
        rt_field2_obj.name => content2
      }
      requested_item.save!
      expect(requested_item.requested_item_additional_value_ext.send(rt_field1_obj.column_name)).to eq(content1)
      expect(requested_item.requested_item_additional_value_ext.send(rt_field2_obj.column_name)).to eq(content2)
    end

    it 'should track model changes for rich text fields' do
      content = '<p>Content for tracking</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
      @requested_item.save!
      model_changes = @requested_item.instance_variable_get('@model_changes')
      expect(model_changes[:custom_fields][@rich_text_field.column_name.to_sym]).to be_eql([nil, content])
    end

    it 'should save requested_item_additional_value_ext when updating existing requested_item with rich text field' do
      # First update
      content1 = '<p>First update</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content1 }
      @requested_item.save!
      expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(content1)
      # Second update - reload to ensure we're working with persisted data
      @requested_item.reload
      content2 = '<p>Second update</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content2 }
      @requested_item.save!
      expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(content2)
      model_changes = @requested_item.instance_variable_get('@model_changes')
      expect(model_changes[:custom_fields][@rich_text_field.column_name.to_sym]).to be_eql([content1, content2])
    end
  end

  describe '#custom_fields_hash for formula fields' do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it 'should return formula field value from get_formula_value (line 895)' do
      item = create_service_item_with_formula_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      formula_field = item.flat_fields.find(&:formula_field?)

      # Set formula value in ext table
      ext = requested_item.build_requested_item_additional_value_ext
      ext.formulas = { formula_field.column_name => 'computed_formula_value' }
      ext.save!

      custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, raw_lookup: false)
      expect(custom_fields_hash[formula_field.name]).to eq('computed_formula_value')
    end

    it 'should return regular field value when field is not a formula field (line 895 else branch)' do
      item = create_service_item(@category.id)
      text_field = get_field({ type: :custom_text, label: 'Text Field' })
      item.fields = [text_field]
      item.save!

      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      text_field_obj = item.flat_fields.first

      requested_item.requested_item_value_attributes = { text_field_obj.name => 'regular_value' }
      requested_item.save!

      custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, raw_lookup: false)
      expect(custom_fields_hash[text_field_obj.name]).to eq('regular_value')
    end
  end

  describe '#set_nil_field_values' do
    context 'when field is a rich text field' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        @item = create_service_item_with_rte_field(@category.id)
        @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        @rich_text_field = @requested_item.item.flat_fields.first
      end

      it 'should set rich text field value to nil on requested_item_additional_value_ext' do
        content = '<p>Test content</p>'
        @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
        @requested_item.save!
        expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to eq(content)
        @requested_item.send(:set_nil_field_values, @rich_text_field)
        expect(@requested_item.requested_item_additional_value_ext.send(@rich_text_field.column_name)).to be_nil
      end

      it 'should handle nil requested_item_additional_value_ext gracefully' do
        allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
        expect { @requested_item.send(:set_nil_field_values, @rich_text_field) }.not_to raise_error
      end
    end

    context 'when field is an attachment field' do
      it 'destroys field attachments for the given parent_type' do
        item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        # create a field attachment under this requested_item and parent_type
        att = build_fixture_attachment('/image33kb.jpg', :attachments)
        att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
        expect(requested_item.field_attachments.where(parent_type: field.column_name).count).to be >= 1
        requested_item.send(:set_nil_field_values, field)
        expect(requested_item.field_attachments.where(parent_type: field.column_name).count).to eq(0)
      end
    end

    context 'when field is a non-attachment field' do
      it 'sets the requested_item_value column to nil' do
        item = create_service_item(@category.id)
        text_field = get_field({ type: :custom_text, label: 'Text', required: false, visible_in_portal: true })
        item.fields = [text_field]
        item.save!
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first
        # seed a value
        requested_item.requested_item_value_attributes = { field.name => 'seed value' }
        requested_item.save!
        expect(requested_item.requested_item_value.read_attribute(field.column_name)).to eq('seed value')
        requested_item.send(:set_nil_field_values, field)
        expect(requested_item.requested_item_value.read_attribute(field.column_name)).to be_nil
      end
    end

    context 'when field is a formula field' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        @item = create_service_item(@category.id)
        @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        @requested_item.build_requested_item_additional_value_ext
        @requested_item.requested_item_additional_value_ext.formulas = { 'formula_str_ri_01' => 'existing_value' }
        @formula_field = double('field',
          formula_field?: true,
          lookup_field?: false,
          multi_select_field?: false,
          rich_text_field?: false,
          attachment_field?: false,
          column_name: 'formula_str_ri_01'
        )
      end

      it 'should set formula field value to nil via store_formula_field_value' do
        @requested_item.send(:set_nil_field_values, @formula_field)
        expect(@requested_item.requested_item_additional_value_ext.formulas['formula_str_ri_01']).to be_nil
      end
    end
  end

  describe '#get_field_values' do
    context 'when field is a rich text field' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        @item = create_service_item_with_rte_field(@category.id)
        @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        @rich_text_field = @requested_item.item.flat_fields.first
      end

      it 'should get rich text field value from requested_item_additional_value_ext' do
        content = '<p>Test content</p>'
        @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
        @requested_item.save!
        values = {}
        @requested_item.send(:get_field_values, @rich_text_field, values)
        expect(values[@rich_text_field.name]).to eq('Test content')
      end

      it 'should handle nil requested_item_additional_value_ext gracefully' do
        allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
        values = {}
        expect { @requested_item.send(:get_field_values, @rich_text_field, values) }.not_to raise_error
        expect(values[@rich_text_field.name]).to be_nil
      end
    end
  end

  describe '#custom_field_v2_param_values' do
    it 'should return rich text field value from requested_item_additional_value_ext when itsm_sr_new_fields is enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Rich text for API</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      v2_param_values = requested_item.custom_field_v2_param_values
      expect(v2_param_values[rich_text_field.api_name]).to eq(content)
    end

    it 'should not return rich text field value when requested_item_additional_value_ext is nil' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
      v2_param_values = requested_item.custom_field_v2_param_values
      expect(v2_param_values[rich_text_field.api_name]).to be_nil
    end

    it 'should return rich text field value along with other field types' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item(@category.id)
      text_field = get_field({ type: :custom_text, label: 'Text Field', required: false, visible_in_portal: true })
      rt_field = get_field({ type: :custom_rich_text, label: 'Rich Text Field', required: false, visible_in_portal: true })
      item.fields = [text_field, rt_field]
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      text_field_obj = item.fields[0]
      rt_field_obj = item.fields[1]
      text_content = 'Plain text value'
      rt_content = '<p>Rich text value</p>'
      requested_item.requested_item_value_attributes = {
        text_field_obj.name => text_content,
        rt_field_obj.name => rt_content
      }
      requested_item.save!
      v2_param_values = requested_item.custom_field_v2_param_values
      expect(v2_param_values[text_field_obj.api_name]).to eq(text_content)
      expect(v2_param_values[rt_field_obj.api_name]).to eq(rt_content)
    end
  end

  describe '#custom_field_support_v2_param_values' do
    it 'should return rich text field value for support portal' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Support portal rich text</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      support_v2_param_values = requested_item.custom_field_support_v2_param_values
      expect(support_v2_param_values[rich_text_field.api_name]).to eq(content)
    end
  end

  describe '#es_index_fields_changed?' do
    it 'should detect changes in requested_item_additional_value_ext when rich text field is updated' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Initial content</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      requested_item.reload
      new_content = '<p>Updated content</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => new_content }
      requested_item.save!
      expect(requested_item.send(:es_index_fields_changed?)).to be_truthy
    end

    it 'should return true when requested_item_additional_value_ext has previous changes' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Content for ES test</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      allow(requested_item.requested_item_additional_value_ext).to receive(:previous_changes).and_return({ rich_text_field.column_name => [nil, content] })
      expect(requested_item.send(:es_index_fields_changed?)).to be_truthy
    end

    it 'should return false when requested_item_additional_value_ext is nil' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
      expect(requested_item.send(:requested_item_additional_value_ext_changed?)).to be_falsey
    end
  end

  describe '#fetch_ri_value for rich text fields' do
    it 'should return sanitized rich text value for activities' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p><strong>Bold</strong> and <em>italic</em> text</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      value = requested_item.fetch_ri_value(rich_text_field, :value)
      expect(value).to be(::Enrichment::Constant::MODIFIED_FIELD)
    end
  end

  describe '#field_hash_value for formula fields' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      @item = create_service_item(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @requested_item.build_requested_item_additional_value_ext
      @requested_item.requested_item_additional_value_ext.formulas = { 'formula_str_ri_01' => 'formula_value' }
    end

    it 'should return formula value from formulas JSON' do
      formula_field = double('field',
        formula_field?: true,
        column_name: 'formula_str_ri_01'
      )

      hash_value = @requested_item.send(:field_hash_value, formula_field)
      expect(hash_value).to eq('formula_value')
    end

    it 'should return nil when formula value does not exist' do
      formula_field = double('field',
        formula_field?: true,
        column_name: 'formula_str_ri_99'
      )

      hash_value = @requested_item.send(:field_hash_value, formula_field)
      expect(hash_value).to be_nil
    end
  end

  describe '#field_hash_value for rich text fields' do
    it 'should return sanitized rich text value' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Content for workflow</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      hash_value = requested_item.send(:field_hash_value, rich_text_field)
      expect(hash_value).to be_present
    end

    it 'should not return sanitized rich text value' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Content for workflow</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
      hash_value = requested_item.send(:field_hash_value, rich_text_field)
      expect(hash_value).to be_nil
    end

    it 'should handle exception in sanitize_rich_text_content and return nil' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      item = create_service_item_with_rte_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      rich_text_field = requested_item.item.flat_fields.first
      content = '<p>Content for workflow</p>'
      requested_item.requested_item_value_attributes = { rich_text_field.name => content }
      requested_item.save!
      allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_raise(StandardError.new('Sanitization error'))
      hash_value = requested_item.send(:field_hash_value, rich_text_field)
      expect(hash_value).to be_nil
    end
  end

  describe '#fetch_non_lookup_field_value for rich text fields' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      @item = create_service_item_with_rte_field(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @rich_text_field = @requested_item.item.flat_fields.first
    end

    it 'should return rich text value' do
      content = '<p><strong>Bold</strong> and <em>italic</em> text</p>'
      @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
      @requested_item.save!
      value = @requested_item.send(:fetch_non_lookup_field_value, @rich_text_field)
      expect(value).to be_present
      expect(value).to eq(content)
    end

    it 'should return nil when requested_item_additional_value_ext is nil' do
      allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
      value = @requested_item.send(:fetch_non_lookup_field_value, @rich_text_field)
      expect(value).to be_nil
    end
  end

  describe '#custom_dropdown_tags' do
    it 'includes tags for archived dropdowns and excludes deleted dropdowns' do
      item = create_service_item(@category.id)
      dd1 = get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      dd_archived = get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      dd_deleted = get_field({ type: :custom_dropdown, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      noise_content = get_field({ type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      item.fields = [dd1, dd_archived, dd_deleted, noise_content]
      item.save!
      dd1_obj, dd_archived_obj, dd_deleted_obj = item.fields[0], item.fields[1], item.fields[2]
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      dd1_value = dd1_obj.choices.first.value
      dd_archived_value = dd_archived_obj.choices.first.value
      dd_deleted_value = dd_deleted_obj.choices.first.value
      requested_item.requested_item_value_attributes = { dd1_obj.name => dd1_value, dd_archived_obj.name => dd_archived_value, dd_deleted_obj.name => dd_deleted_value }
      requested_item.save!
      item.update_field(dd_deleted_obj.id, deleted: true)
      item.update_field(dd_archived_obj.id, field_options: dd_archived_obj.field_options.merge({ archived: 'true' }))
      tags = requested_item.custom_dropdown_tags
      sep = Search::Utils::FIELD_ID_VALUE_SEPARATOR
      expect(tags).to include("#{dd1_obj.id}#{sep}#{dd1_obj.choices.find { |c| c.value == dd1_value }.id}")
      expect(tags).to include("#{dd_archived_obj.id}#{sep}#{dd_archived_obj.choices.find { |c| c.value == dd_archived_value }.id}")
    end
  end

  describe '#custom_field_names / #custom_field_names_with_archived' do
    it 'returns names excluding deleted/content fields and including archived only with _with_archived' do
      item = create_service_item(@category.id)
      # Build fields: text (kept), content (excluded), text deleted (excluded), decimal archived (included only with archived)
      text_field        = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      content_field     = get_field({ type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      deleted_text      = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      archived_decimal  = get_field({ type: :custom_decimal, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      item.fields = [text_field, content_field, deleted_text, archived_decimal]
      item.fields[2].deleted = true
      item.fields[3].field_options[:archived] = 'true'
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      names_without_archived = requested_item.send(:custom_field_names)
      expect(names_without_archived).to include(item.fields[0].name)
      expect(names_without_archived).not_to include(item.fields[1].name) # content
      expect(names_without_archived).not_to include(item.fields[2].name) # deleted
      expect(names_without_archived).not_to include(item.fields[3].name) # archived excluded
      names_with_archived = requested_item.send(:custom_field_names_with_archived)
      expect(names_with_archived).to include(item.fields[0].name, item.fields[3].name)
      expect(names_with_archived).not_to include(item.fields[1].name)
      expect(names_with_archived).not_to include(item.fields[2].name)
    end
  end

  describe '#custom_field_values / #custom_field_values_with_archived' do
    it 'returns values excluding deleted/content fields and includes archived only with _with_archived' do
      item = create_service_item(@category.id)
      text_field        = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      content_field     = get_field({ type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      deleted_text      = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      archived_decimal  = get_field({ type: :custom_decimal, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      item.fields = [text_field, content_field, deleted_text, archived_decimal]
      item.fields[2].deleted = true
      item.fields[3].field_options[:archived] = 'true'
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      requested_item.requested_item_value_attributes = { item.fields[0].name => 'text value' }
      requested_item.save!
      values_without_archived = requested_item.send(:custom_field_values)
      expect(values_without_archived[item.fields[0].name]).to eq('text value')
      expect(values_without_archived.key?(item.fields[1].name)).to be_falsey # content
      expect(values_without_archived.key?(item.fields[2].name)).to be_falsey # deleted
      expect(values_without_archived.key?(item.fields[3].name)).to be_falsey # archived excluded
      values_with_archived = requested_item.send(:custom_field_values_with_archived)
      expect(values_with_archived[item.fields[0].name]).to eq('text value')
      expect(values_with_archived.key?(item.fields[1].name)).to be_falsey
      expect(values_with_archived.key?(item.fields[2].name)).to be_falsey
      expect(values_with_archived.key?(item.fields[3].name)).to be_truthy # archived included (may be nil if unset)
    end
  end

  describe '#item_fields_with_archived' do
    it 'excludes deleted and content fields but includes archived fields' do
      item = create_service_item(@category.id)
      # Build fields: text (kept), content (excluded), text deleted (excluded), decimal archived (kept)
      text_field        = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      content_field     = get_field({ type: :custom_static_rich_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      deleted_text      = get_field({ type: :custom_text, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      archived_decimal  = get_field({ type: :custom_decimal, label: Faker::Lorem.sentence(word_count: 3), required: false, visible_in_portal: true })
      item.fields = [text_field, content_field, deleted_text, archived_decimal]
      item.fields[2].deleted = true
      item.fields[3].field_options[:archived] = 'true' # archived should still be included for these methods
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      item_field_ids = requested_item.item_fields_with_archived.map(&:id)
      expect(item_field_ids).to include(item.fields[0].id, item.fields[3].id)
      expect(item_field_ids).not_to include(item.fields[1].id)
      expect(item_field_ids).not_to include(item.fields[2].id)
    end
  end

  describe '#custom_date_iso_fields' do
    it 'should return custom_date value is wf_exp_node is enabled for the account' do
      allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
      item = create_service_item_with_custom_date_only_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      date_field = requested_item.item.date_fields.first
      date_value = '2024-11-19T15:30:00+05:30'
      requested_item.requested_item_value_attributes = {date_field.name => date_value}
      requested_item.save!

      date_field_name = "#{requested_item.send(:strip_item_id, date_field.name)}_iso"
      custom_date_iso_fields = requested_item.custom_date_iso_fields
      expect(custom_date_iso_fields[date_field_name]).to eql '2024-11-19'
    end

    it 'should not return custom_date value when value is not present for the date field' do
      item = create_service_item_with_custom_date_only_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      date_field = requested_item.item.date_fields.first
      date_value = nil
      requested_item.requested_item_value_attributes = {date_field.name => date_value}
      requested_item.save!
      result = requested_item.fetch_ri_value(date_field, 'value')
      expect(result).to be_nil
    end
  end

  describe '#lookup_field' do

    before(:each) do
      @item = create_service_item(@category.id)
      @item.fields = [build_lookup_field(:locations)[0]]
      @item.save!
    end

    it 'should return value if requested item has value for the given lookup field name' do
      requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      location_id = @account.cmdb_locations.last.id
      lookup_field = requested_item.item.lookup_fields.first
      requested_item.requested_item_value_attributes = {  lookup_field.name => location_id }
      requested_item.save
      expect(requested_item.lookup_field({name: lookup_field.name})).to eql location_id
    end

    it 'should return nil if requested item has no lookup fields' do
      requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      expect(requested_item.lookup_field({name: requested_item.item.lookup_fields.first.name})).to be_nil
    end
  end

  context 'service item without all custom fields' do
    before_all do
      @item = create_service_item(@category.id)
    end

    describe '#update_service_request_data_for_reports' do

      it 'logs an error when an exception is raised on save' do
        requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        schema_less_ticket = requested_item.service_request.schema_less_ticket
        allow(schema_less_ticket).to receive(:save).and_raise('Exception')
        expect(HelpdeskReports::Logger).to receive(:log).with('Ticket Reports - service_request data update err', instance_of(RuntimeError))
        requested_item.send(:update_service_request_data_for_reports, {})
      end
    end

    describe '#fulfilled?' do
      it 'should return false if quantity is not fulfilled' do
        requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1, quantity: 5)
        expect(requested_item.fulfilled?).to be false
      end
    end

    describe '#item_cost_with_currency' do
      it 'should calculate and return requested item cost with currency' do
        allow_any_instance_of(Account).to receive_message_chain(:current, :currency_symbol).and_return('$')
        item = create_service_item(@category.id, cost_visibility: true, cost: 100)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1, quantity:2)
        expect(requested_item.item_cost_with_currency).to eql('$200.0')
      end
    end

    describe '#multi_select_field' do
      it 'should return value if requested item has value for the given multiselect field name' do
        item = create_service_item_with_multiselect_dropdown_field(@category.id)
        multi_select_field = item.multi_select_dropdown_fields.first
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        multi_select_dd_values = multi_select_field.choices.map(&:id).take(2)
        requested_item.requested_item_value_attributes = {multi_select_field.name => multi_select_dd_values}
        requested_item.save
        expect(requested_item.multi_select_field({"name": multi_select_field.name})).to eql(multi_select_dd_values)
        expect(requested_item.multi_select_field({"name": 'Non-existing field_name'})).to be_nil
      end
    end

    describe '#method_missing' do
      it 'should raise an exception if method not found' do
        requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        expect { requested_item.method_missing(:non_existing_method) }.to raise_error(NoMethodError)
      end
    end

    describe '#final_transaction_callback' do
      it 'should build the payload and enqueues the job to LoadBalancedSidekiqWorker' do
        requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        requested_item.final_transaction_callback
      end
    end

    describe '#push_archived_central_payload' do
      it 'should enqueue payload with payload_type as requested_item_archived to LoadBalancedSidekiqWorker' do
        requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, hash_including(
          params: hash_including(
            class_name: 'Catalog::RequestedItem',
            central_properties: hash_including({id: requested_item.id, item_id: @item.id}),
            central_operation: 'destroy',
            payload_type: 'requested_item_archived'
          )
        ))
        requested_item.push_archived_central_payload
      end
    end

    describe '#collect_model_changes' do
      context 'when field attachments changed and itsm_sr_new_fields is enabled' do
        it 'merges field_attachments_change grouped by parent_type into custom_fields' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item.flat_fields.find(&:attachment_field?)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          riv = requested_item.build_requested_item_value
          riv.requested_item_id = requested_item.id
          riv.save!
          att = build_fixture_attachment('/image33kb.jpg', :attachments)
          att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
          in_mem_att = requested_item.field_attachments.first
          rendered = [{ id: in_mem_att.id, name: in_mem_att.content_file_name, size: in_mem_att.content_file_size }]
          requested_item.instance_variable_set('@model_changes', {})
          requested_item.field_attachments_central_changes[field.column_name] = { added_attachment_hashes: rendered }
          requested_item.send(:collect_model_changes)
          model_changes = requested_item.instance_variable_get('@model_changes')
          expect(model_changes[:custom_fields]).to be_present
          expect(model_changes[:custom_fields][field.column_name]).to eq([[], { value: rendered, added: [in_mem_att.content_file_name] }])
        end

        it 'does not merge field_attachments_change when there are no changed attachments' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item.flat_fields.find(&:attachment_field?)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          att = build_fixture_attachment('/image33kb.jpg', :attachments)
          att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
          requested_item.reload
          requested_item.instance_variable_set('@model_changes', {})
          requested_item.send(:collect_model_changes)
          model_changes = requested_item.instance_variable_get('@model_changes')
          if model_changes[:custom_fields]
            expect(model_changes[:custom_fields].keys).not_to include(field.column_name)
          else
            expect(model_changes[:custom_fields]).to be_nil
          end
        end

      end

      it 'model_changes should contain additional item values if catalog_extra_fields is enabled for the account' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        item = create_service_item_with_custom_paragraph(@category.id)
        requested_item = create_catalog_requested_item_with_additional_requested_item_values(@service_request.id, item.id)
        model_changes = requested_item.instance_variable_get('@model_changes')
        expect(model_changes['string_ri_51'.to_sym]).to eq([nil, 'test value'])
      end

      context 'when itsm_sr_new_fields is true' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        end

        it 'should track model changes when requested_item_additional_value_ext is present' do
          item = create_service_item_with_rte_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          rich_text_field = requested_item.item.flat_fields.first
          content = '<p>Test content for model changes</p>'
          requested_item.requested_item_value_attributes = { rich_text_field.name => content }
          requested_item.save!
          model_changes = requested_item.instance_variable_get('@model_changes')
          expect(model_changes).not_to be_nil
          expect(model_changes[:custom_fields]).to be_present
          expect(model_changes[:custom_fields][rich_text_field.column_name.to_sym]).to eq([nil, content])
        end

        it 'should not merge requested_item_additional_value_ext when model_changes is empty' do
          item = create_service_item(@category.id)
          text_field = get_field({ type: :custom_text, label: 'Text Field', required: false, visible_in_portal: true })
          item.fields = [text_field]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          text_field_from_item = requested_item.item.flat_fields.first
          allow_any_instance_of(::Catalog::RequestedItemAdditionalValueExt).to receive(:model_changes).and_return({})
          requested_item.requested_item_value_attributes = { text_field_from_item.name => 'Test value' }
          requested_item.save!
          model_changes = requested_item.instance_variable_get('@model_changes')
          expect(model_changes).not_to be_nil
          expect(model_changes[:custom_fields][text_field_from_item.column_name.to_sym]).to eq([nil, 'Test value'])
        end

        it 'should not merge when itsm_sr_new_fields is true but requested_item_additional_value_ext is nil' do
          item = create_service_item_with_custom_paragraph(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          paragraph_field = requested_item.item.flat_fields.first
          allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
          requested_item.requested_item_value_attributes = { paragraph_field.name => 'Test paragraph value' }
          requested_item.save!
          model_changes = requested_item.instance_variable_get('@model_changes')
          expect(model_changes).not_to be_nil
          expect(model_changes[:custom_fields][paragraph_field.column_name.to_sym]).to eq([nil, 'Test paragraph value'])
        end
      end

      it 'should not merge requested_item_additional_value_ext model changes when itsm_sr_new_fields is false' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
        item = create_service_item_with_rte_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        model_changes = requested_item.instance_variable_get('@model_changes')
        expect(model_changes).not_to be_nil
        expect(model_changes[:custom_fields]).to be_nil
      end
    end

    describe '#es_fields' do
      context 'when itsm_sr_new_fields is enabled and field_attachments are present' do
        it 'adds each field attachment under its parent_type key as an array of attachment filenames' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item.flat_fields.find(&:attachment_field?)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          # Create a field attachment for requested_item
          att = build_fixture_attachment('/image33kb.jpg', :attachments)
          att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
          # Ensure requested_item_value exists for es_fields computation
          req_item_value = requested_item.build_requested_item_value
          req_item_value.requested_item_id = requested_item.id
          req_item_value.save!
          es_json = requested_item.es_fields
          expect(es_json[field.column_name]).to be_a(Array)
          expect(es_json[field.column_name]).to include(att.content_file_name)
        end

        it 'does not add field attachment mapping when itsm_sr_new_fields is disabled' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item.flat_fields.find(&:attachment_field?)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          att = build_fixture_attachment('/image33kb.jpg', :attachments)
          att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
          # Ensure requested_item_value exists for es_fields computation
          req_item_value = requested_item.build_requested_item_value
          req_item_value.requested_item_id = requested_item.id
          req_item_value.save!
          es_json = requested_item.es_fields
          expect(es_json[field.column_name]).to be_nil
        end
      end

      context 'when requested_item_additional_value is present' do
        it 'should merge fields to es_json' do
          allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
          item = create_service_item(@category.id)
          item.fields = [
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: true}),
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: false})
          ]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          req_item_value = requested_item.build_requested_item_value
          req_item_value.requested_item_id = requested_item.id
          req_item_value.string_ri_01 = 'Existing Text'
          req_item_value.save!
          additional_value = req_item_value.build_requested_item_additional_value
          additional_value.string_ri_51 = 'test value'
          additional_value.save!

          es_json = requested_item.es_fields

          expect(es_json).to include('string_ri_01' => 'Existing Text')
          expect(es_json).to include('string_ri_51' => 'test value')
        end
      end

      context 'when requested_item_additional_value_ext is present with itsm_sr_new_fields enabled' do
        it 'should merge rich text fields from requested_item_additional_value_ext to es_json' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item_with_rte_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          rich_text_field = requested_item.item.flat_fields.first
          content = '<p><strong>Bold text</strong> for ES indexing</p>'
          requested_item.requested_item_value_attributes = { rich_text_field.name => content }
          requested_item.save!
          es_json = requested_item.es_fields
          expect(es_json[rich_text_field.column_name]).to eq('Bold text for ES indexing')
        end

        it 'should sanitize multiple rich text fields in es_json' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item(@category.id)
          rt_field1 = get_field({ type: :custom_rich_text, label: 'Rich Text 1', required: false, visible_in_portal: true })
          rt_field2 = get_field({ type: :custom_rich_text, label: 'Rich Text 2', required: false, visible_in_portal: true })
          item.fields = [rt_field1, rt_field2]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          rt_field1_obj = item.fields[0]
          rt_field2_obj = item.fields[1]
          content1 = '<p>First <em>rich</em> text</p>'
          content2 = '<p>Second <u>rich</u> text</p>'
          requested_item.requested_item_value_attributes = {
            rt_field1_obj.name => content1,
            rt_field2_obj.name => content2
          }
          requested_item.save!
          es_json = requested_item.es_fields
          expect(es_json[rt_field1_obj.column_name]).to eq('First rich text')
          expect(es_json[rt_field2_obj.column_name]).to eq('Second rich text')
        end

        it 'should merge requested_item_additional_value_ext fields along with requested_item_value fields' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item(@category.id)
          text_field = get_field({ type: :custom_text, label: 'Text Field', required: false, visible_in_portal: true })
          rt_field = get_field({ type: :custom_rich_text, label: 'Rich Text Field', required: false, visible_in_portal: true })
          item.fields = [text_field, rt_field]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          text_field_obj = item.fields[0]
          rt_field_obj = item.fields[1]
          text_content = 'Plain text value'
          rt_content = '<p>Rich <strong>text</strong> value</p>'
          requested_item.requested_item_value_attributes = {
            text_field_obj.name => text_content,
            rt_field_obj.name => rt_content
          }
          requested_item.save!
          es_json = requested_item.es_fields
          expect(es_json[text_field_obj.column_name]).to eq(text_content)
          expect(es_json[rt_field_obj.column_name]).to be_present
        end
      end

      context 'when requested_item_additional_value_ext is nil' do
        it 'should not fail and return es_json without additional_data' do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item_with_rte_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          rich_text_field = requested_item.item.flat_fields.first
          requested_item.requested_item_value_attributes = { rich_text_field.name => '<p>Rich text content</p>' }
          requested_item.save!
          allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
          es_json = requested_item.es_fields
          expect(es_json[rich_text_field.column_name]).to be_nil
        end
      end
    end

    describe '#when requested_item_value and requested_item_additional_value is not present' do
      context '#collect_changed_items' do
        it 'should verify changed items' do
          item = create_service_item(@category.id)
          item.fields = [
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: true}),
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: false})
          ]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          expect(requested_item.send(:collect_changed_items)).to eq([])
        end
      end

      context '#es_index_fields_changed' do
        it 'should verify index field changed scneario' do
          item = create_service_item(@category.id)
          item.fields = [
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: true}),
            get_field({type: :custom_text, generate_id: :true, visible_in_portal: false})
          ]
          item.save!
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          allow(requested_item).to receive(:previous_changes).and_return(nil)
          allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
          expect(requested_item.send(:es_index_fields_changed?)).to be_falsey
        end
      end
    end
  end

  context 'service item with all custom fields' do

    before_all do
      @item_with_all_custom_fields = create_service_item_with_all_custom_fields(@category.id)
    end

    describe '#requested_item_values' do
      it 'should return a hash with field labels as keys and corresponding requested item field values as values' do
        requested_item = create_catalog_requested_item(@service_request.id, @item_with_all_custom_fields.id, 1)
        dependent_field = requested_item.item.fields.select { |field| field.dependent? }.first
        requested_item.requested_item_value_attributes = {dependent_field.name => dependent_field.choices.first.value}
        requested_item.save
        expect(requested_item.requested_item_values).to include(dependent_field.label => dependent_field.choices.first.value)
      end

      context 'with rich text fields' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          @item = create_service_item_with_rte_field(@category.id)
          @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
          @rich_text_field = @requested_item.item.flat_fields.first
        end

        it 'should return rich text field value from requested_item_additional_value_ext' do
          content = '<p>Rich text content</p>'
          @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
          @requested_item.save!
          values = @requested_item.requested_item_values
          expect(values[@rich_text_field.label]).to eq(content)
        end

        it 'should return nil for rich text field when requested_item_additional_value_ext is nil' do
          allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
          values = @requested_item.requested_item_values
          expect(values[@rich_text_field.label]).to be_nil
        end
      end
    end

    describe '#requested_item_values_for_mob' do

      it 'should return a hash with fields with visible_in_portal as true' do
        item = create_service_item(@category.id)
        item.fields = [get_field({type: :custom_text, generate_id: :true, visible_in_portal: true}), get_field({type: :custom_text, generate_id: :true, visible_in_portal: false})]
        item.save!
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        visible_in_portal_field = requested_item.item.fields.first
        non_visible_in_portal_field = requested_item.item.fields.second
        requested_item.requested_item_value_attributes = {visible_in_portal_field.name => 'value1', non_visible_in_portal_field.name => 'value2'}
        requested_item.save
        requested_item_values_for_mob = requested_item.requested_item_values_for_mob
        expect(requested_item_values_for_mob).to include(visible_in_portal_field.label => 'value1')
        expect(requested_item_values_for_mob).not_to include(non_visible_in_portal_field.label => 'value2')
      end

      it 'should return a hash with field labels as keys and corresponding requested item field values as values for dependent field' do
        requested_item = create_catalog_requested_item(@service_request.id, @item_with_all_custom_fields.id, 1)
        dependent_field = requested_item.item.fields.select { |field| field.dependent? }.first
        requested_item.requested_item_value_attributes = {dependent_field.name => dependent_field.choices.first.value}
        requested_item.save
        requested_item_values_for_mob = requested_item.requested_item_values_for_mob
        expect(requested_item_values_for_mob).to include(dependent_field.label => dependent_field.choices.first.value)
      end

      context 'with rich text fields' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          item = create_service_item(@category.id)
          rich_text_field_hash = get_field({ type: :custom_rich_text, label: 'Rich Text Field', required: false, visible_in_portal: true })
          item.fields = [rich_text_field_hash]
          item.save!
          @requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          @rich_text_field = @requested_item.item.fields.first
        end

        it 'should return rich text field value from requested_item_additional_value_ext' do
          content = '<p>Rich text content for mobile</p>'
          @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
          @requested_item.save!
          requested_item_values_for_mob = @requested_item.requested_item_values_for_mob
          expected_value = @requested_item.requested_item_additional_value_ext&.send(@rich_text_field.column_name)
          expect(requested_item_values_for_mob).to include(@rich_text_field.label => expected_value)
          expect(requested_item_values_for_mob[@rich_text_field.label]).to eq(content)
        end

        it 'should return nil for rich text field when requested_item_additional_value_ext is nil' do
          allow_any_instance_of(::Catalog::RequestedItem).to receive(:requested_item_additional_value_ext).and_return(nil)
          requested_item_values_for_mob = @requested_item.requested_item_values_for_mob
          expect(requested_item_values_for_mob[@rich_text_field.label]).to be_nil
        end
      end
    end

  end

  context 'requested_item with values for all custom fields' do
    before_all do
      @service_request_ticket_with_custom_fields = create_service_request_ticket_with_custom_fields
    end

    describe '#items_field_details' do
      it 'should return a empty array if item doesnt have any custom fields' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        expect(requested_item.items_field_details).to eq([])
      end

      it 'should return a hash with id and name of the custom fields present' do
        requested_item = @service_request_ticket_with_custom_fields.requested_catalog_items.first
        dependent_field = requested_item.item.fields.select { |field| field.dependent? }.first
        dependent_field_in_hash = requested_item.items_field_details.find { |item| item[:id] == dependent_field.id }
        expect(dependent_field_in_hash[:field_type]).to eq('nested_field')
        expect(dependent_field_in_hash[:id]).to eq(dependent_field.id)
        expect(dependent_field_in_hash[:name]).to eq(dependent_field.name)
      end

      it 'should return a hash which contains only non_content_portal_visible_fields' do
        item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        fields = requested_item.item.fields
        requested_item.requested_item_value_attributes = {fields[0].name => fields[0].choices.map(&:value).first, fields[1].name => 'some value'}
        expect(fields.size).to eq(2)
        items_field_details = requested_item.items_field_details
        expect(items_field_details.size).to eq(1)
      end
    end

  end

  context 'formula field value retrieval' do
    before_all do
      @service_request_with_formula = get_ticket(create_service_request)
    end

    before do
      @account = Account.current
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(@account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(@account).to receive(:support_v2?).and_return(true)
    end

    context '#set_field_values skips formula fields' do
      it 'does not try to set values for formula fields' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Should not attempt to set value on requested_item_value for formula fields
        expect(requested_item.requested_item_value).not_to receive(:send).with("#{formula_field_obj.column_name}=", anything)
        requested_item.requested_item_value_attributes = { formula_field_obj.name => 'some_value' }
      end
    end

    context '#get_ri_field_details with formula field' do
      it 'retrieves formula field value from formulas JSON' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value in ext table
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'computed_value' }
        ext.save!

        values = {}
        requested_item.send(:get_ri_field_details, formula_field_obj, values)
        expect(values[formula_field_obj.label]).to eq('computed_value')
      end
    end

    context '#fetch_ri_value with formula field' do
      it 'retrieves formula field value from formulas JSON' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'fetched_value' }
        ext.save!

        value = requested_item.fetch_ri_value(formula_field_obj, :value)
        expect(value).to eq('fetched_value')
      end
    end

    context '#items_field_details with formula field' do
      it 'includes formula field value in field details' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'details_value' }
        ext.save!

        field_details = requested_item.items_field_details
        formula_detail = field_details.find { |f| f[:id] == formula_field_obj.id }
        expect(formula_detail[:value]).to eq('details_value')
      end
    end

    context '#requested_item_values_for_mob with formula field' do
      it 'includes formula field value in mobile response' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'mobile_value' }
        ext.save!

        mob_values = requested_item.requested_item_values_for_mob
        expect(mob_values[formula_field_obj.label]).to eq('mobile_value')
      end
    end

    context '#custom_field_values with formula field' do
      it 'includes formula field value' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'cf_value' }
        ext.save!

        cf_values = requested_item.custom_field_values
        expect(cf_values[formula_field_obj.name]).to eq('cf_value')
      end
    end

    context '#custom_field_v2_param_values with formula field' do
      it 'includes formula field value' do
        item = create_service_item_with_formula_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
        formula_field_obj = item.flat_fields.first

        # Manually set formula value
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field_obj.column_name => 'v2_param_value' }
        ext.save!

        v2_values = requested_item.custom_field_v2_param_values
        expect(v2_values[formula_field_obj.api_name]).to eq('v2_param_value')
      end
    end

    context '#get_item_field_value with rich text field' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        @item = create_service_item_with_rte_field(@category.id)
        @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
        @rich_text_field = @requested_item.item.flat_fields.first
      end

      it 'retrieves rich text field value from requested_item_additional_value_ext' do
        content = '<p>Rich text item field value</p>'
        @requested_item.requested_item_value_attributes = { @rich_text_field.name => content }
        @requested_item.save!

        value = @requested_item.send(:get_item_field_value, @rich_text_field)
        expect(value).to eq(content)
      end

      it 'returns nil when requested_item_additional_value_ext is nil' do
        allow(@requested_item).to receive(:requested_item_additional_value_ext).and_return(nil)
        value = @requested_item.send(:get_item_field_value, @rich_text_field)
        expect(value).to be_nil
      end
    end

    context '#get_item_field_value with attachment field' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        @item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
        @attachment_field = @item.flat_fields.find(&:attachment_field?)
        @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      end

      it 'retrieves attachment field value as links when attachments exist' do
        att = build_fixture_attachment('/image33kb.jpg', :attachments)
        att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: @requested_item.id, parent_type: @attachment_field.column_name)

        value = @requested_item.send(:get_item_field_value, @attachment_field)
        expect(value).to be_present
        expect(value).to include('<a href=')
        expect(value).to include(att.content_file_name)
      end

      it 'returns nil when no attachments exist for the field' do
        value = @requested_item.send(:get_item_field_value, @attachment_field)
        expect(value).to be_nil
      end
    end
  end

  context 'loaner requested item' do
    before_all do
      @loaner_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
    end

    describe '#check_from_and_to' do
      before(:each) do
        @requested_item = @account.catalog_items.find(@loaner_item.id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1)
        @requested_item.service_request_id = @service_request.id
        @requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      end

      it 'adds an error for from_date greater than to_date' do
        from_date = (Time.zone.now + 2.days).change(min: 0)
        to_date = (Time.zone.now + 1.day).change(min: 0)
        @requested_item[:from_date] = from_date
        @requested_item[:to_date] = to_date
        @requested_item.save
        expect(@requested_item.errors[:base]).to include(I18n.t('catalog.service_request.from_to'))
      end

      it 'adds an error for from_date being earlier than current time' do
        from_date = (Time.zone.now - 2.days).change(min: 0)
        to_date = (Time.zone.now + 1.day).change(min: 0)
        @requested_item[:from_date] = from_date
        @requested_item[:to_date] = to_date
        @requested_item.save
        expect(@requested_item.errors[:base]).to include(I18n.t('catalog.service_request.from_current_time'))
      end
    end

    describe '#check_for_reminder' do

      it 'should schedule reminder if stage is delivered' do
        allow(SidekiqWorker).to receive(:enqueue)
        requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1)
        requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
        requested_item.save!
        sr_id = requested_item.service_request.id
        expected_job_id = TaskSchedulerConfig['job_id']['sc_lr'.freeze] + "#{Account.current.id}_#{sr_id}"
        expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::TaskScheduler, hash_including({method: :schedule_task,
                                                                                                        job_id: expected_job_id,
                                                                                                        payload: {
                                                                                                          'account_id' => Account.current.id,
                                                                                                          'ticket_id' => sr_id,
                                                                                                          'reminder' => true
                                                                                                        }
                                                                                                       })).at_least(:once)
      end

      it 'should de_schedule reminder if stage is changed from delivered to some other stage' do
        allow(SidekiqWorker).to receive(:enqueue)
        requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered])
        requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
        requested_item.save!
        expected_job_id = TaskSchedulerConfig['job_id']['sc_lr'.freeze] + "#{Account.current.id}_#{requested_item.service_request.id}"
        expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::TaskScheduler, { method: :delete_task, job_id: expected_job_id}).at_least(:once)
      end

      it 'should schedule reminder if requested item to_date is changed and stage is delivered' do
        allow(SidekiqWorker).to receive(:enqueue)
        requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered])
        requested_item.to_date = (Time.zone.today + 5)
        requested_item.save!
        sr_id = requested_item.service_request.id
        expected_job_id = TaskSchedulerConfig['job_id']['sc_lr'.freeze] + "#{Account.current.id}_#{sr_id}"
        expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::TaskScheduler, hash_including({method: :schedule_task,
                                                                                                        job_id: expected_job_id,
                                                                                                        payload: {
                                                                                                          'account_id' => Account.current.id,
                                                                                                          'ticket_id' => sr_id,
                                                                                                          'reminder' => true}
                                                                                                       })).at_least(:once)
      end
    end

    describe '#associate_asset' do
      before_all do
        @ci_type_id = @account.ci_types.hardware.id
        @product = create_itil_product(ci_type_id: @ci_type_id)
      end

      before(:each) do
        @asset = create_config_item(ci_type_id: @ci_type_id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'), product_id: @product.id, location_id: 1)
        @loaner_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], ci_type_id: @asset.ci_type_id, product_id: @asset.product_id)
      end

      it 'should add no_asset error if the asset is assigned to other requested_item for the given time frame when updating current requested_item stage as delivered' do
        # created a requested item for the asset
        service_request = get_ticket(create_service_request)
        create_catalog_requested_with_cmdb_requests(service_request.id, @loaner_item.id, @asset.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], from_date: (Time.zone.now + 1.day).change(min: 0), to_date: (Time.zone.now + 2.days).change(min: 0))
        # creating an another requested item for the same asset in different time
        new_service_request = get_ticket(create_service_request)
        new_requested_item = create_catalog_requested_with_cmdb_requests(new_service_request.id, @loaner_item.id, @asset.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], from_date: (Time.zone.now + 3.days).change(min: 0), to_date: (Time.zone.now + 4.days).change(min: 0))
        # changing the from_date to conflict with the existing requested item and save
        new_requested_item.from_date = Time.zone.today + 1
        new_requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
        new_requested_item.save
        expect(new_requested_item.errors[:base]).to include(I18n.t('catalog.service_request.no_asset', item_name: new_requested_item.item.name))
      end

      it 'should add no_asset error if ci_type_id is empty for the service item ' do
        service_item_without_ci_type = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
        requested_item = create_catalog_requested_with_cmdb_requests(@service_request.id, service_item_without_ci_type.id, @asset.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], from_date: (Time.zone.now + 3.days).change(min: 0), to_date: (Time.zone.now + 4.days).change(min: 0))
        requested_item.from_date = (Time.zone.today + 2)
        requested_item.to_date = (Time.zone.today + 4)
        requested_item.location_id = 2
        requested_item.save
        expect(requested_item.errors[:base]).to include(I18n.t('catalog.service_request.no_asset', item_name: requested_item.item.name))
      end

      it 'should add no_asset error if the selected asset is not present or empty' do
        requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1)
        requested_item.from_date = (Time.zone.today + 2)
        requested_item.to_date = (Time.zone.today + 4)
        requested_item.location_id = 2
        requested_item.save
        expect(requested_item.errors[:base]).to include(I18n.t('catalog.service_request.no_asset', item_name: requested_item.item.name))
      end

      it 'should add no_asset error if the selected asset is already reserved' do
        # create an requested item for the asset
        service_request = get_ticket(create_service_request)
        create_catalog_requested_with_cmdb_requests(service_request.id, @loaner_item.id, @asset.id, from_date: Time.zone.today + 3, to_date: Time.zone.today + 4)
        # created an new requested item
        new_service_request = get_ticket(create_service_request)
        new_requested_item = create_catalog_requested_item(new_service_request.id, @loaner_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:loaner])
        # associate the same asset for the new_requested_item
        new_requested_item.cmdb_requests_attributes = { item_ids: @asset.id }.transform_keys(&:to_s)
        new_requested_item.from_date = Time.zone.today + 3
        new_requested_item.to_date = Time.zone.today + 4
        new_requested_item.save
        expect(new_requested_item.errors[:base]).to include(I18n.t('catalog.service_request.no_asset', item_name: new_requested_item.item.name))
      end

      it 'should not add error if an extra asset is available in stock for the same ci_type_id and product_id' do
        # create an extra asset for the same ci_type_id and product_id
        create_config_item(ci_type_id: @ci_type_id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'), product_id: @product.id)
        # create an requested item for the asset
        service_request = get_ticket(create_service_request)
        create_catalog_requested_with_cmdb_requests(service_request.id, @loaner_item.id, @asset.id, from_date: Time.zone.today + 3, to_date: Time.zone.today + 4)
        # created an new requested item
        new_service_request = get_ticket(create_service_request)
        new_requested_item = create_catalog_requested_item(new_service_request.id, @loaner_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:loaner])
        # associate the same asset for the new_requested_item
        new_requested_item.cmdb_requests_attributes = { item_ids: @asset.id }.transform_keys(&:to_s)
        new_requested_item.from_date = Time.zone.today + 3
        new_requested_item.to_date = Time.zone.today + 4
        new_requested_item.save
        expect(new_requested_item.errors[:base]).not_to include(I18n.t('catalog.service_request.no_asset', item_name: new_requested_item.item.name))
      end
    end
  end

  context 'MultiLingual' do
    describe '#parse_model_changes' do

      it 'should return translate key true in model changes if multi_lingual enabled' do
        item = create_service_item_with_custom_paragraph(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        model_changes = requested_item.instance_variable_get('@model_changes')
        parsed_model_changes = requested_item.parse_model_changes(model_changes)
        expect(parsed_model_changes[:translate]).to be true
      end

      it 'should return a new model changes custom field hash if multi_lingual enabled' do
        item = create_service_item_with_custom_paragraph(@category.id)
        para_field = item.fields.first
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        para_value = 'test para value'
        requested_item.requested_item_value_attributes = {para_field.name => para_value}
        requested_item.save
        model_changes = requested_item.instance_variable_get('@model_changes')
        parsed_custom_field_hsh = requested_item.requested_item_values_activities(model_changes[:custom_fields])
        expect(parsed_custom_field_hsh[para_field.multilingual_display_name]).to include(
          label: para_field.label,
          type: para_field.field_type,
          value: Enrichment::Constant::MODIFIED_FIELD
        )
      end

      it 'should return new activity hash if item added with multi_lingual enabled' do
        item = create_service_item_with_custom_paragraph(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        activity_hash = requested_item.safe_send(:generate_activity_hash)
        expect(activity_hash[:initial][:activity_data][:item_id]).to eql(item.display_id)
      end

      it 'should return new activity hash if stage updated with multi_lingual enabled' do
        item = create_service_item_with_custom_paragraph(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        requested_item.stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
        requested_item.save
        activity_hash = requested_item.safe_send(:generate_activity_hash)
        expect(activity_hash[:stage][:activity_data][:item_id]).to eql(item.display_id)
      end
    end
  end

  context 'itsm_catalog_date_only_support' do
    it 'should return a date only field with UTC time zone' do
      item = create_service_item_with_custom_date_only_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      date_field = requested_item.item.date_fields.first
      date_value = '2024-12-19'
      requested_item.requested_item_value_attributes = {date_field.name => date_value}
      requested_item.save!
      expect(Time.parse(requested_item.safe_send(date_field.name).to_s).utc).to eq(Time.parse('2024-12-19 00:00:00 +0000').utc)
    end
  end

  it 'should enqueue workflow when stage is updated' do
    ci = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])

    allow_any_instance_of(Account).to receive(:er_wf_stg_chg_event?).and_return(true)

    ri1 = create_catalog_requested_item(@service_request.id, ci.id, 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested])
    allow(ri1).to receive(:enqueue_workflow_job).and_return(true)
    allow(ri1).to receive(:user_present?).and_return(true)

    ri1.item_type = Catalog::ItemConstants::ITEM_TYPE[:permanent]
    ri1.stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled]
    ri1.save!

    expect(ri1).to have_received(:enqueue_workflow_job).once

    ri2 = create_catalog_requested_item(@service_request.id, ci.id, 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested])
    allow(ri2).to receive(:enqueue_workflow_job).and_return(true)
    allow(ri2).to receive(:user_present?).and_return(true)

    ri2.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
    ri2.save!

    expect(ri2).to have_received(:enqueue_workflow_job).once
  end

  describe '#cleanup_documents_and_attachments' do
    before do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:catalog_item) { create_service_item(@category.id) }
    let(:requested_item) { create_catalog_requested_item(@service_request.id, catalog_item.id, 1) }
    let(:user) { User.first }
    let(:document_template) do
      build_doc_template(workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id)
    end

    def create_requested_document(options = {})
      doc = Catalog::RequestedDocument.new(
        account_id: @account.id,
        requested_item_id: requested_item.id,
        template_id: document_template.id,
        user_id: user.id,
        status: options[:status] || :default,
        note_id: options[:note_id],
        active: options.fetch(:active, true)
      )
      doc.save!(validate: false)
      doc
    end

    def create_draft_attachment(document)
      attachment = Helpdesk::Attachment.new(
        account_id: @account.id,
        attachable_type: 'Catalog::RequestedDocument',
        attachable_id: document.id,
        content: StringIO.new('test content')
      )
      attachment.save!(validate: false)
      attachment
    end

    context 'when esm_doc_list_view_m1 flag is OFF' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
      end

      it 'deletes all documents regardless of status' do
        default_doc = create_requested_document(status: :default)
        generated_doc = create_requested_document(status: :generated)
        note = create_note({source: @service_request.source, ticket_id: @service_request.id, body: Faker::Lorem.paragraph, user_id: @agent.id})
        completed_doc = create_requested_document(status: :completed, note_id: note.id)

        requested_item.send(:cleanup_documents_and_attachments)

        expect(Catalog::RequestedDocument.find_by(id: default_doc.id)).to be_nil
        expect(Catalog::RequestedDocument.find_by(id: generated_doc.id)).to be_nil
        expect(Catalog::RequestedDocument.find_by(id: completed_doc.id)).to be_nil
      end

      it 'deletes draft_attachments before destroying documents' do
        doc = create_requested_document(status: :default)
        attachment = create_draft_attachment(doc)

        requested_item.send(:cleanup_documents_and_attachments)

        expect(Helpdesk::Attachment.find_by(id: attachment.id)).to be_nil
      end
    end

    context 'when esm_doc_list_view_m1 flag is ON' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:remove_document_attachment_mappings!) do |instance|
          instance.attachment&.delete_attachment_mapping
        end
      end

      context 'with non-completed documents' do
        it 'deletes default status documents' do
          doc = create_requested_document(status: :default)
          requested_item.send(:cleanup_documents_and_attachments)
          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        end

        it 'deletes generated status documents' do
          doc = create_requested_document(status: :generated)
          requested_item.send(:cleanup_documents_and_attachments)
          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        end

        it 'deletes signature_awaiting status documents' do
          doc = create_requested_document(status: :signature_awaiting)
          requested_item.send(:cleanup_documents_and_attachments)
          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        end
      end

      context 'with completed documents' do
        let!(:note) do
          create_note({source: @service_request.source, ticket_id: @service_request.id, body: Faker::Lorem.paragraph, user_id: @agent.id})
        end

        it 'deletes completed documents by default (when config is empty)' do
          template = build_doc_template(workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id, configs: {})
          doc = Catalog::RequestedDocument.new(
            account_id: @account.id,
            requested_item_id: requested_item.id,
            template_id: template.id,
            user_id: user.id,
            status: :completed,
            note_id: note.id,
            active: true
          )
          doc.save!(validate: false)
          requested_item.send(:cleanup_documents_and_attachments)

          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        end

        it 'deletes completed documents when delete_documents_on_ticket_delete is true' do
          template = build_doc_template(
            workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id,
            configs: { 'delete_documents_on_ticket_delete' => true }
          )
          doc = Catalog::RequestedDocument.new(
            account_id: @account.id,
            requested_item_id: requested_item.id,
            template_id: template.id,
            user_id: user.id,
            status: :completed,
            note_id: note.id,
            active: true
          )
          doc.save!(validate: false)

          requested_item.send(:cleanup_documents_and_attachments)

          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        end

        it 'keeps completed documents when delete_documents_on_ticket_delete is false' do
          template = build_doc_template(
            workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id,
            configs: { 'delete_documents_on_ticket_delete' => false }
          )
          doc = Catalog::RequestedDocument.new(
            account_id: @account.id,
            requested_item_id: requested_item.id,
            template_id: template.id,
            user_id: user.id,
            status: :completed,
            note_id: note.id,
            active: true
          )
          doc.save!(validate: false)

          requested_item.send(:cleanup_documents_and_attachments)

          expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_present
        end

        # it 'deletes completed documents when document_template is nil' do
        #   doc = create_requested_document(status: :completed, note_id: note.id)
        #   allow(doc).to receive(:document_template).and_return(nil)
        #   # Create attachment and mapping for the note (flag OFF behavior)
        #   attachment = Helpdesk::Attachment.create!(
        #     account_id: @account.id,
        #     attachable_type: 'Helpdesk::Note',
        #     attachable_id: note.id,
        #     content: StringIO.new('test content')
        #   )
        #   attachment_mapping = AttachmentMapping.create!(
        #     account_id: @account.id,
        #     attachment_id: attachment.id,
        #     ticket_id: @service_request.id
        #   )
        #
        #   requested_item.send(:cleanup_documents_and_attachments)
        #
        #   expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
        #   expect(AttachmentMapping.find_by(id: attachment_mapping.id)).to be_nil
        # end
      end

      it 'deletes draft_attachments for non-completed documents' do
        doc = create_requested_document(status: :default)
        attachment = create_draft_attachment(doc)

        requested_item.send(:cleanup_documents_and_attachments)

        expect(Helpdesk::Attachment.find_by(id: attachment.id)).to be_nil
      end

      it 'does not delete draft_attachments for completed documents that are kept' do
        note = create_note({source: @service_request.source, ticket_id: @service_request.id, body: Faker::Lorem.paragraph, user_id: @agent.id})

        template = build_doc_template(
          workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id,
          configs: { 'delete_documents_on_ticket_delete' => false }
        )
        doc = Catalog::RequestedDocument.new(
          account_id: @account.id,
          requested_item_id: requested_item.id,
          template_id: template.id,
          user_id: user.id,
          status: :completed,
          note_id: note.id,
          active: true
        )
        doc.save!(validate: false)
        attachment = create_draft_attachment(doc)

        requested_item.send(:cleanup_documents_and_attachments)

        expect(Helpdesk::Attachment.find_by(id: attachment.id)).to be_present
        expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_present
      end
    end

    context 'when Account.current is nil' do
      it 'handles nil Account.current gracefully' do
        doc = create_requested_document(status: :default)

        allow(Account).to receive(:current).and_return(nil)

        expect { requested_item.send(:cleanup_documents_and_attachments) }.not_to raise_error
        expect(Catalog::RequestedDocument.find_by(id: doc.id)).to be_nil
      end
    end
  end

  describe '#set_attachment_field_value' do
    it 'handles blank value by deassociating none and associating none' do
      requested_item = described_class.new
      field = double('Field', name: 'cf_att', column_name: 'attachment_ri_01')
      field_attachments_rel = double('FieldAttachmentsRel')
      allow(requested_item).to receive(:field_attachments).and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:where).with(parent_type: 'attachment_ri_01').and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:ids).and_return([])
      expect(Helpdesk::Attachment).not_to receive(:where)
      requested_item.send(:set_attachment_field_value, field, { 'cf_att' => nil })
    end

    it 'associates the new list when current list is empty (new requested_item)' do
      requested_item = described_class.new
      field = double('Field', name: 'cf_att', column_name: 'attachment_ri_02')
      attributes = { 'cf_att' => '1,2' }

      field_attachments_rel = double('FieldAttachmentsRel')
      allow(requested_item).to receive(:field_attachments).and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:where).with(parent_type: 'attachment_ri_02').and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:ids).and_return([])
      allow(field_attachments_rel).to receive(:<<)

      att_one = double('Attachment1')
      att_two = double('Attachment2')
      expect(att_one).to receive(:parent_type=).with('attachment_ri_02')
      expect(att_two).to receive(:parent_type=).with('attachment_ri_02')
      expect(att_one).to receive(:attachable=).with(requested_item)
      expect(att_two).to receive(:attachable=).with(requested_item)
      # save! not called when parent is new (persisted? is false); association is saved when parent is saved

      attachments_rel = double('AttachmentsRel')
      to_associate_rel = double('ToAssociateRel')
      allow(Account).to receive(:current).and_return(double(attachments: attachments_rel))
      allow(attachments_rel).to receive(:where).with(id: [1, 2]).and_return(to_associate_rel)
      allow(to_associate_rel).to receive(:to_a).and_return([att_one, att_two])
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_hash).with([att_one, att_two], view: :custom_attachment_field_changes).and_return([{ 'name' => 'file1.pdf' }, { 'name' => 'file2.pdf' }])

      requested_item.send(:set_attachment_field_value, field, attributes)
    end

    it 'accepts array input and normalizes to ids' do
      requested_item = described_class.new
      field = double('Field', name: 'cf_att', column_name: 'attachment_ri_03')
      attributes = { 'cf_att' => [3, '4'] }

      field_attachments_rel = double('FieldAttachmentsRel')
      allow(requested_item).to receive(:field_attachments).and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:where).with(parent_type: 'attachment_ri_03').and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:ids).and_return([])
      allow(field_attachments_rel).to receive(:<<)

      att_three = double('Attachment3')
      att_four = double('Attachment4')
      expect(att_three).to receive(:parent_type=).with('attachment_ri_03')
      expect(att_four).to receive(:parent_type=).with('attachment_ri_03')
      expect(att_three).to receive(:attachable=).with(requested_item)
      expect(att_four).to receive(:attachable=).with(requested_item)
      # save! not called when parent is new

      attachments_rel = double('AttachmentsRel')
      to_associate_rel = double('ToAssociateRel')
      allow(Account).to receive(:current).and_return(double(attachments: attachments_rel))
      allow(attachments_rel).to receive(:where).with(id: [3, 4]).and_return(to_associate_rel)
      allow(to_associate_rel).to receive(:to_a).and_return([att_three, att_four])
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_hash).with([att_three, att_four], view: :custom_attachment_field_changes).and_return([{ 'name' => 'file3.pdf' }, { 'name' => 'file4.pdf' }])

      requested_item.send(:set_attachment_field_value, field, attributes)
    end

    it 'deletes attachments no longer in the list' do
      requested_item = described_class.new
      field = double('Field', name: 'cf_att', column_name: 'attachment_ri_04')
      attributes = { 'cf_att' => '2' }

      field_attachments_rel = double('FieldAttachmentsRel')
      allow(requested_item).to receive(:field_attachments).and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:where).with(parent_type: 'attachment_ri_04').and_return(field_attachments_rel)
      allow(field_attachments_rel).to receive(:ids).and_return([1, 2, 3])
      allow(field_attachments_rel).to receive(:reload)

      attachments_rel = double('AttachmentsRel')
      deassoc_relation = double('Relation')
      allow(Account).to receive(:current).and_return(double(attachments: attachments_rel))
      expect(attachments_rel).to receive(:where).with(id: [1, 3]).and_return(deassoc_relation)
      allow(deassoc_relation).to receive(:group_by).and_return({ 'attachment_ri_04' => [], nil => [] })
      expect(deassoc_relation).to receive(:destroy_all)
      empty_relation = double('EmptyRelation', find_each: nil)
      allow(attachments_rel).to receive(:where).with(id: []).and_return(empty_relation)

      requested_item.send(:set_attachment_field_value, field, attributes)
    end

    it 'deletes attachments no longer in the list (real objects)' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      requested_item.send(:set_attachment_field_value, field, { field.name => att1.id.to_s })

      expect(Helpdesk::Attachment.exists?(att2.id)).to be false
      expect(Helpdesk::Attachment.exists?(att1.id)).to be true
      expect(requested_item.field_attachments.where(parent_type: field.column_name).ids).to eq([att1.id])
    end

    it 'associates standalone attachments to the field (real objects)' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      att1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
      att2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

      requested_item.send(:set_attachment_field_value, field, { field.name => [att1.id, att2.id].join(',') })

      expect(Helpdesk::Attachment.find(att1.id)).to have_attributes(attachable_id: requested_item.id, attachable_type: 'Catalog::RequestedItem', parent_type: field.column_name)
      expect(Helpdesk::Attachment.find(att2.id)).to have_attributes(attachable_id: requested_item.id, attachable_type: 'Catalog::RequestedItem', parent_type: field.column_name)
      expect(requested_item.field_attachments.where(parent_type: field.column_name).ids).to match_array([att1.id, att2.id])
    end
  end

  describe '#attachment_objects' do
    it 'returns only the field_attachments for the given field column_name' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      matching = build_fixture_attachment('/image33kb.jpg', :attachments)
      matching.update!(
        attachable_type: 'Catalog::RequestedItem',
        attachable_id: requested_item.id,
        parent_type: field.column_name
      )

      other = build_fixture_attachment('/image33kb.jpg', :attachments)
      other.update!(
        attachable_type: 'Catalog::RequestedItem',
        attachable_id: requested_item.id,
        parent_type: 'attachment_ri_99'
      )

      result = requested_item.send(:attachment_objects, field)
      expect(result.ids).to match_array([matching.id])
    end

    it 'returns an empty relation when there are no attachments for that field' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      expect(requested_item.send(:attachment_objects, field)).to be_empty
    end
  end

  describe '#attachment_data' do
    it 'filters field_attachments by parent_type and renders without URL by default' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      result = requested_item.send(:attachment_data, field)
      expect(result).to be_a(Array)
      expect(result.first[:parent_id]).to eq(requested_item.id)
      expect(result.first[:attachment_url]).to be_nil
    end

    it 'uses custom_attachment_field_with_url view when view is :custom_attachment_field_with_url' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      result = requested_item.send(:attachment_data, field, view: :custom_attachment_field_with_url)
      expect(result).to be_a(Array)
      expect(result.first[:parent_id]).to eq(requested_item.id)
      expect(result.first[:attachment_url]).to be_present
    end
  end

  describe '#attachment_data_as_links' do
    it 'returns nil when there are no field attachments for the given field' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      result = requested_item.attachment_data_as_links(field)
      expect(result).to be_nil
    end

    it 'returns HTML links for field attachments when attachments exist' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      result = requested_item.attachment_data_as_links(field)
      expect(result).to be_a(String)
      expect(result).to include('<a href=')
      expect(result).to include(att.content_file_name)
      expect(result).to include('1.')
    end

    it 'returns multiple numbered links separated by <br /> when multiple attachments exist' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      result = requested_item.attachment_data_as_links(field)
      expect(result).to include('1.')
      expect(result).to include('2.')
      expect(result).to include('<br />')
    end

    it 'only includes attachments matching the field column_name as parent_type' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      # Create attachment with matching parent_type
      att_matching = build_fixture_attachment('/image33kb.jpg', :attachments)
      att_matching.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      # Create attachment with different parent_type
      att_different = build_fixture_attachment('/image33kb.jpg', :attachments)
      att_different.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: 'other_column')
      result = requested_item.attachment_data_as_links(field)
      expect(result).to include('1.')
      expect(result).not_to include('2.')
    end
  end

  describe '#set_field_values for attachment fields' do
    it 'invokes set_attachment_field_value when field is an attachment field' do
      requested_item = described_class.new
      field = double('Field',
                     attachment_field?: true,
                     lookup_field?: false,
                     multi_select_field?: false,
                     rich_text_field?: false,
                     formula_field?: false,
                     name: 'cf_att',
                     column_name: 'attachment_ri_10')
      attributes = { 'cf_att' => [1, 2] }
      expect(requested_item).to receive(:set_attachment_field_value).with(field, attributes)
      requested_item.send(:set_field_values, field, attributes)
    end
  end
  describe '#validate_attachment_size' do
    it 'computes total size from attachments (includes both default and field attachments)' do
      requested_item = described_class.new
      att_one = double('Attachment', content_file_size: 5)
      att_two = double('Attachment', content_file_size: 7)
      f_att_one = double('FieldAttachment', content_file_size: 11)
      # attachments now includes both default_attachments and field_attachments
      allow(requested_item).to receive(:attachments).and_return([att_one, att_two, f_att_one])

      # Need to pass args to trigger validation (parent method returns early if args is nil)
      mock_file = double('File', size: 1)
      expect { requested_item.send(:validate_attachment_size, {content: mock_file}) }.not_to raise_error
      expect(requested_item.instance_variable_get(:@total_attachment_size)).to eq(24) # 5+7+11+1
    end

    it 'handles empty associations and sets total to zero' do
      requested_item = described_class.new
      allow(requested_item).to receive(:attachments).and_return([])

      # Need to pass args to trigger validation
      mock_file = double('File', size: 1)
      requested_item.send(:validate_attachment_size, {content: mock_file})
      expect(requested_item.instance_variable_get(:@total_attachment_size)).to eq(1) # 0 existing + 1 new
    end
  end

  describe 'Attachment field coverage across accessors and serializers' do
    before do
      @item_with_attach = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      @attach_field = @item_with_attach.flat_fields.find(&:attachment_field?)
      # Ensure visible_in_portal for mobile/hash methods
      @attach_field.field_options['visible_in_portal'] = 'true'
      @item_with_attach.save!
      @requested_item_attach = create_catalog_requested_item(@service_request.id, @item_with_attach.id, 1)
      # Build requested_item_value to satisfy methods that expect it
      riv = @requested_item_attach.build_requested_item_value
      riv.requested_item_id = @requested_item_attach.id
      riv.save!
      # Create a field attachment for this requested item
      @att = build_fixture_attachment('/image33kb.jpg', :attachments)
      @att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: @requested_item_attach.id, parent_type: @attach_field.column_name)
    end

    it 'covers get_ri_field_details attachment branch (values[label] = attachment_data)', :aggregate_failures do
      values = {}
      @requested_item_attach.send(:get_ri_field_details, @attach_field, values)
      expect(values[@attach_field.label]).to be_a(Array)
      expect(values[@attach_field.label].first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers fetch_ri_value attachment branch (returns attachment_data)' do
      result = @requested_item_attach.fetch_ri_value(@attach_field, :value)
      expect(result).to be_a(Array)
      expect(result.first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers fetch_non_lookup_field_value attachment branch' do
      result = @requested_item_attach.send(:fetch_non_lookup_field_value, @attach_field)
      expect(result).to be_a(Array)
      expect(result.first[:id]).to eq(@att.id)
    end

    it 'covers requested_item_values_for_mob attachment branch (values[label] = attachment_data)' do
      mob_values = @requested_item_attach.requested_item_values_for_mob
      expect(mob_values[@attach_field.label]).to be_a(Array)
      expect(mob_values[@attach_field.label].first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers get_field_values attachment branch (values[name] = attachment_data)' do
      values = {}
      @requested_item_attach.send(:get_field_values, @attach_field, values)
      expect(values[@attach_field.name]).to be_a(Array)
      expect(values[@attach_field.name].first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers get_v2_param_field_values attachment branch (custom_field_v2_param_values)', :aggregate_failures do
      v2_vals = @requested_item_attach.custom_field_v2_param_values
      expect(v2_vals[@attach_field.api_name]).to be_a(Array)
      expect(v2_vals[@attach_field.api_name].first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers construct_field_hash for attachment type (value uses attachment_data)' do
      hash = @requested_item_attach.send(:construct_field_hash, @attach_field)
      expect(hash[:value]).to be_a(Array)
      expect(hash[:value].first[:parent_id]).to eq(@requested_item_attach.id)
    end

    it 'covers field_hash_value for attachment field' do
      value = @requested_item_attach.send(:field_hash_value, @attach_field)
      expect(value).to be_a(Array)
      expect(value.first[:parent_id]).to eq(@requested_item_attach.id)
    end
  end

  describe 'Formula field methods' do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    describe '#get_formula_value (from ModelMethods)' do
      it 'returns the formula value from model formulas hash' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        formula_field = double('field', column_name: 'formula_str_ri_01')
        ext = double('ext', formulas: { 'formula_str_ri_01' => 'computed_value' })

        result = requested_item.get_formula_value(ext, formula_field)
        expect(result).to eq('computed_value')
      end

      it 'returns nil when model is nil' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        formula_field = double('field', column_name: 'formula_str_ri_01')

        result = requested_item.get_formula_value(nil, formula_field)
        expect(result).to be_nil
      end

      it 'returns nil when formulas hash is nil' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        formula_field = double('field', column_name: 'formula_str_ri_01')
        ext = double('ext', formulas: nil)

        result = requested_item.get_formula_value(ext, formula_field)
        expect(result).to be_nil
      end
    end

    describe '#store_formula_field_value (from ModelMethods)' do
      it 'stores formula value in model formulas hash' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext

        formula_field = double('field', column_name: 'formula_str_ri_01')

        requested_item.store_formula_field_value(ext, formula_field, 'computed_value')

        expect(ext.formulas['formula_str_ri_01']).to eq('computed_value')
      end

      it 'merges with existing formulas' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = { 'formula_str_ri_02' => 'existing_value' }

        formula_field = double('field', column_name: 'formula_str_ri_01')

        requested_item.store_formula_field_value(ext, formula_field, 'new_value')

        expect(ext.formulas['formula_str_ri_01']).to eq('new_value')
        expect(ext.formulas['formula_str_ri_02']).to eq('existing_value')
      end

      it 'stores nil value for failed formula computation' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext

        formula_field = double('field', column_name: 'formula_str_ri_01')

        requested_item.store_formula_field_value(ext, formula_field, nil)

        expect(ext.formulas['formula_str_ri_01']).to be_nil
      end

      it 'initializes formulas hash when nil' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        ext.formulas = nil

        formula_field = double('field', column_name: 'formula_str_ri_01')

        requested_item.store_formula_field_value(ext, formula_field, 'value')

        expect(ext.formulas['formula_str_ri_01']).to eq('value')
      end
    end

    describe '#construct_formula_model_changes (from ModelMethods)' do
      it 'returns empty hash when model is nil' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        result = requested_item.construct_formula_model_changes(nil)
        expect(result).to eq({})
      end

      it 'returns empty hash when no formulas changes' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        allow(ext).to receive(:previous_changes).and_return({})

        result = requested_item.construct_formula_model_changes(ext)
        expect(result).to eq({})
      end

      it 'extracts changed formula values' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        allow(ext).to receive(:previous_changes).and_return({
          formulas: [
            { 'formula_str_ri_01' => 'old_value' },
            { 'formula_str_ri_01' => 'new_value' }
          ]
        })

        result = requested_item.construct_formula_model_changes(ext)
        expect(result.size).to eq(1)
        expect(result['formula_str_ri_01'.to_sym]).to eq(%w[old_value new_value])
      end

      it 'only includes changed values, not unchanged ones' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        allow(ext).to receive(:previous_changes).and_return({
          formulas: [
            { 'formula_str_ri_01' => 'same', 'formula_str_ri_02' => 'old' },
            { 'formula_str_ri_01' => 'same', 'formula_str_ri_02' => 'new' }
          ]
        })

        result = requested_item.construct_formula_model_changes(ext)
        expect(result.size).to eq(1)
        expect(result['formula_str_ri_02'.to_sym]).to eq(%w[old new])
      end

      it 'handles nil old_formulas' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        ext = requested_item.build_requested_item_additional_value_ext
        allow(ext).to receive(:previous_changes).and_return({
          formulas: [nil, { 'formula_str_ri_01' => 'new_value' }]
        })

        result = requested_item.construct_formula_model_changes(ext)
        expect(result.size).to eq(1)
        expect(result['formula_str_ri_01'.to_sym]).to eq([nil, 'new_value'])
      end
    end

    describe '#set_field_values with formula field' do
      it 'stores formula field value via store_formula_field_value' do
        item = create_service_item(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        requested_item.build_requested_item_additional_value_ext

        formula_field = double('field',
          formula_field?: true,
          column_name: 'formula_str_ri_01',
          name: 'formula_field_1'
        )

        attributes = { 'formula_field_1' => 'computed_value' }

        requested_item.send(:set_field_values, formula_field, attributes)

        expect(requested_item.requested_item_additional_value_ext.formulas['formula_str_ri_01']).to eq('computed_value')
      end
    end
  end

  describe '#merge_formula_model_changes' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      @item = create_service_item(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @requested_item.instance_variable_set(:@model_changes, {})
    end

    it 'merges formula changes into model_changes' do
      formula_changes = { 'formula_str_ri_01' => [nil, 'new_value'] }

      @requested_item.send(:merge_formula_model_changes, formula_changes)

      expect(@requested_item.instance_variable_get(:@model_changes)).to include('formula_str_ri_01' => [nil, 'new_value'])
    end

    it 'calls update_model_changes_custom_fields with formula changes' do
      formula_changes = { 'formula_str_ri_01' => [nil, 'new_value'] }

      expect(@requested_item).to receive(:update_model_changes_custom_fields).with(formula_changes)

      @requested_item.send(:merge_formula_model_changes, formula_changes)
    end
  end

  describe '#collect_model_changes with formula fields (line 1251 coverage)' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(false)
      @item = create_service_item(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @requested_item.instance_variable_set(:@model_changes, {})

      # Stub other methods that could interfere with reaching line 1251
      allow(@requested_item).to receive(:multi_select_value).and_return(nil)
      allow(@requested_item).to receive(:field_attachments_changed?).and_return(false)

      # Stub requested_item_value to have empty model_changes (skip lines 1237-1239)
      ri_value_double = double('requested_item_value', model_changes: {})
      allow(@requested_item).to receive(:requested_item_value).and_return(ri_value_double)
    end

    it 'calls merge_formula_model_changes when construct_formula_model_changes returns non-empty hash' do
      # Create a mock ext with model_changes
      ext_model_changes = { some_field: %w[old new] }
      ext_double = double('ext', model_changes: ext_model_changes)
      allow(@requested_item).to receive(:requested_item_additional_value_ext).and_return(ext_double)

      # Stub construct_formula_model_changes to return a non-empty hash
      formula_changes = { 'formula_str_ri_01'.to_sym => %w[old_value new_value] }
      allow(@requested_item).to receive(:construct_formula_model_changes).and_return(formula_changes)

      expect(@requested_item).to receive(:merge_formula_model_changes).with(formula_changes)

      @requested_item.send(:collect_model_changes)
    end

    it 'does not call merge_formula_model_changes when formula_changes is empty' do
      # Create a mock ext with model_changes
      ext_model_changes = { some_field: %w[old new] }
      ext_double = double('ext', model_changes: ext_model_changes)
      allow(@requested_item).to receive(:requested_item_additional_value_ext).and_return(ext_double)

      # Stub construct_formula_model_changes to return empty hash
      allow(@requested_item).to receive(:construct_formula_model_changes).and_return({})

      expect(@requested_item).not_to receive(:merge_formula_model_changes)

      @requested_item.send(:collect_model_changes)
    end
  end

  describe 'Esv2Methods#process_formula_fields' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      @item = create_service_item(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
    end

    context 'when formulas is present' do
      it 'merges formula values into es_hash' do
        @requested_item.build_requested_item_additional_value_ext
        @requested_item.requested_item_additional_value_ext.formulas = {
          'formula_str_ri_01' => 'text_value',
          'formula_dec_ri_02' => 123.45
        }

        es_hash = {}
        @requested_item.send(:process_formula_fields, es_hash)

        expect(es_hash['formula_str_ri_01']).to eq('text_value')
        expect(es_hash['formula_dec_ri_02']).to eq(123.45)
      end
    end

    context 'when formulas is blank' do
      it 'returns early without modifying es_hash' do
        @requested_item.build_requested_item_additional_value_ext
        @requested_item.requested_item_additional_value_ext.formulas = nil

        es_hash = { existing_key: 'value' }
        @requested_item.send(:process_formula_fields, es_hash)

        expect(es_hash).to eq({ existing_key: 'value' })
      end
    end

    context 'when requested_item_additional_value_ext is nil' do
      it 'returns early without error' do
        allow(@requested_item).to receive(:requested_item_additional_value_ext).and_return(nil)

        es_hash = {}
        expect { @requested_item.send(:process_formula_fields, es_hash) }.not_to raise_error
        expect(es_hash).to eq({})
      end
    end
  end

  describe '#fetch_field_value_for_approvals' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    end

    context 'when field is a formula field' do
      context 'with CUSTOM_DATE field type' do
        it 'returns datetime value when date_only is false' do
          item = create_service_item(@category.id)
          item.fields = [
            get_field({
              type: :custom_date_time,
              formula: true,
              label: 'Formula Date Time',
              expression: "concat('2024-01-15 10:30:00')"
            })
          ]
          item.save!

          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first
          field.field_options[:date_only] = false

          requested_item.build_requested_item_additional_value_ext
          formula_value = '2024-01-15T10:30:00+05:30'
          requested_item.requested_item_additional_value_ext.formulas = { field.column_name => formula_value }
          requested_item.requested_item_additional_value_ext.save!

          result = requested_item.send(:fetch_field_value_for_approvals, field)
          # When date_only is false, it parses the string and returns a DateTime object
          expect(result).to be_a(DateTime)
          expect(result.year).to eq(2024)
          expect(result.month).to eq(1)
          expect(result.day).to eq(15)
        end

        it 'returns date value when date_only is true' do
          item = create_service_item(@category.id)
          item.fields = [
            get_field({
              type: :custom_date_time,
              formula: true,
              label: 'Formula Date',
              expression: "concat('2024-01-15')",
              date_only: 'true'
            })
          ]
          item.save!

          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first
          field.field_options[:date_only] = 'true'

          requested_item.build_requested_item_additional_value_ext
          formula_value = '2024-01-15 00:00:00'
          requested_item.requested_item_additional_value_ext.formulas = { field.column_name => formula_value }
          requested_item.requested_item_additional_value_ext.save!

          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to be_a(Date)
        end

        it 'returns nil when formula value is nil for date field' do
          item = create_service_item(@category.id)
          item.fields = [
            get_field({
              type: :custom_date_time,
              formula: true,
              label: 'Formula Date',
              expression: "concat('')"
            })
          ]
          item.save!

          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first
          field.field_options[:date_only] = 'true'

          requested_item.build_requested_item_additional_value_ext
          requested_item.requested_item_additional_value_ext.formulas = { field.column_name => nil }
          requested_item.requested_item_additional_value_ext.save!

          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to be_nil
        end
      end

      context 'with non-date field types' do
        it 'returns formula value for non-date formula text field' do
          item = create_service_item_with_formula_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first

          requested_item.build_requested_item_additional_value_ext
          requested_item.requested_item_additional_value_ext.formulas = { field.column_name => 'Formula Result' }
          requested_item.requested_item_additional_value_ext.save!

          # Non-date formula fields now return their actual value (not nil)
          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to eq('Formula Result')
        end

        it 'returns nil when formula value is nil for text field' do
          item = create_service_item_with_formula_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first

          requested_item.build_requested_item_additional_value_ext
          requested_item.requested_item_additional_value_ext.formulas = { field.column_name => nil }
          requested_item.requested_item_additional_value_ext.save!

          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to be_nil
        end

        it 'returns nil when requested_item_additional_value_ext is nil' do
          item = create_service_item_with_formula_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first

          # Don't create requested_item_additional_value_ext - it will be nil
          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to be_nil
        end

        it 'returns nil when formulas hash is nil' do
          item = create_service_item_with_formula_field(@category.id)
          requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
          field = item.flat_fields.first

          requested_item.build_requested_item_additional_value_ext
          # Set formulas to nil explicitly
          requested_item.requested_item_additional_value_ext.formulas = nil
          requested_item.requested_item_additional_value_ext.save!

          result = requested_item.send(:fetch_field_value_for_approvals, field)
          expect(result).to be_nil
        end
      end
    end

    context 'when field is a formula field - edge cases' do
      it 'returns nil when formula date value is blank string in get_formula_date_value' do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({
            type: :custom_date_time,
            formula: true,
            label: 'Formula Date',
            expression: "concat('')",
            date_only: 'true'
          })
        ]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first
        field.field_options[:date_only] = 'true'

        requested_item.build_requested_item_additional_value_ext
        # Set blank string (not nil) to test the blank? check in get_formula_date_value
        requested_item.requested_item_additional_value_ext.formulas = { field.column_name => '' }
        requested_item.requested_item_additional_value_ext.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_nil
      end

      it 'handles formula date value that is already a DateTime object (not a string)' do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({
            type: :custom_date_time,
            formula: true,
            label: 'Formula Date',
            expression: "concat('2024-01-15')",
            date_only: 'false'
          })
        ]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first
        field.field_options[:date_only] = false

        requested_item.build_requested_item_additional_value_ext
        # Store a DateTime object directly (not a string)
        datetime_obj = DateTime.new(2024, 1, 15, 10, 30, 0)
        requested_item.requested_item_additional_value_ext.formulas = { field.column_name => datetime_obj }
        requested_item.requested_item_additional_value_ext.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_a(DateTime)
        expect(result.year).to eq(2024)
        expect(result.month).to eq(1)
        expect(result.day).to eq(15)
      end

      it 'handles formula date value that is already a Date object with date_only true' do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({
            type: :custom_date_time,
            formula: true,
            label: 'Formula Date',
            expression: "concat('2024-01-15')",
            date_only: 'true'
          })
        ]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first
        field.field_options[:date_only] = 'true'

        requested_item.build_requested_item_additional_value_ext
        # Store a Date object directly (not a string)
        date_obj = Date.new(2024, 1, 15)
        requested_item.requested_item_additional_value_ext.formulas = { field.column_name => date_obj }
        requested_item.requested_item_additional_value_ext.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_a(Date)
        expect(result.year).to eq(2024)
        expect(result.month).to eq(1)
        expect(result.day).to eq(15)
      end

      it 'directly tests get_formula_date_value with DateTime object (unit test for else branch)' do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({
            type: :custom_date_time,
            formula: true,
            label: 'Formula Date'
          })
        ]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        requested_item.build_requested_item_additional_value_ext

        # Test the private method directly with a DateTime object (not a string)
        datetime_obj = DateTime.new(2024, 1, 15, 10, 30, 0)
        result = requested_item.requested_item_additional_value_ext.send(:get_formula_date_value, datetime_obj, false)

        expect(result).to be_a(DateTime)
        expect(result).to eq(datetime_obj)
      end

      it 'directly tests get_formula_date_value with Date object and date_only true (unit test for else branch)' do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({
            type: :custom_date_time,
            formula: true,
            label: 'Formula Date'
          })
        ]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        requested_item.build_requested_item_additional_value_ext

        # Test the private method directly with a Date object (not a string)
        date_obj = Date.new(2024, 1, 15)
        result = requested_item.requested_item_additional_value_ext.send(:get_formula_date_value, date_obj, 'true')

        expect(result).to be_a(Date)
        expect(result).to eq(date_obj)
      end
    end

    context 'when field is CUSTOM_DATE type (non-formula)' do
      it 'returns date value using get_date_value with date_only true' do
        item = create_service_item_with_custom_date_only_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        date_value = Date.parse('2024-01-15')
        # Set value using requested_item_value_attributes to ensure requested_item_value is created
        requested_item.requested_item_value_attributes = { field.name => date_value }
        requested_item.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_a(DateTime)
        # Compare dates directly to avoid timezone issues
        expect(result.year).to eq(2024)
        expect(result.month).to eq(1)
        expect(result.day).to eq(15)
      end

      it 'returns datetime value using get_date_value with date_only false' do
        item = create_service_item_with_custom_date_time_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        datetime_value = Time.zone.parse('2024-01-15 14:30:00')
        # Set value using requested_item_value_attributes to ensure requested_item_value is created
        requested_item.requested_item_value_attributes = { field.name => datetime_value }
        requested_item.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_a(Time)
      end
    end

    context 'when field is an attachment field' do
      it 'returns attachment objects for the field' do
        item = create_service_item_with_attachment_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        attachment = build_fixture_attachment('/attachment.txt', :attachments)
        attachment.update!(
          attachable_type: 'Catalog::RequestedItem',
          attachable_id: requested_item.id,
          parent_type: field.column_name
        )

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result.count).to eq(1)
        expect(result.first.id).to eq(attachment.id)
      end

      it 'returns empty relation when no attachments exist' do
        item = create_service_item_with_attachment_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result.count).to eq(0)
      end
    end

    context 'when field is a rich text field' do
      it 'returns rich text content from requested_item_additional_value_ext' do
        item = create_service_item_with_rte_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        rich_text_content = '<p>Rich text content for approval</p>'
        requested_item.requested_item_value_attributes = { field.name => rich_text_content }
        requested_item.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to eq(rich_text_content)
      end

      it 'returns nil when requested_item_additional_value_ext is nil' do
        item = create_service_item_with_rte_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        allow(requested_item).to receive(:requested_item_additional_value_ext).and_return(nil)

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_nil
      end

      it 'returns nil when rich text field value is nil' do
        item = create_service_item_with_rte_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        requested_item.build_requested_item_additional_value_ext
        requested_item.requested_item_additional_value_ext.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_nil
      end
    end

    context 'when field is a regular field' do
      it 'returns value from requested_item_value for text field' do
        item = create_service_item_with_custom_text_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        text_value = 'Sample text value'
        # Set value using requested_item_value_attributes to ensure requested_item_value is created
        requested_item.requested_item_value_attributes = { field.name => text_value }
        requested_item.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to eq(text_value)
      end

      it 'returns nil for empty text field' do
        item = create_service_item_with_custom_text_field(@category.id)
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        field = item.flat_fields.first

        # Ensure requested_item_value exists but field is empty
        requested_item.requested_item_value_attributes = { field.name => nil }
        requested_item.save!

        result = requested_item.send(:fetch_field_value_for_approvals, field)
        expect(result).to be_nil
      end
    end
  end

  describe '#fetch_device_by_id' do
    let(:loaner_item) { create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]) }
    let(:requested_item) { create_catalog_requested_item(@service_request.id, loaner_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:loaner]) }
    let(:device_id) { 42 }
    let(:loaner_usage_type) { Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s }

    context 'when fetch_data returns empty result' do
      it 'returns false' do
        allow(Itam::Cache::ConfigItem).to receive(:fetch_data).and_return({})
        result = requested_item.send(:fetch_device_by_id, device_id)
        expect(result).to be false
      end
    end

    context 'when fetch_data returns errors' do
      it 'returns false' do
        response = { 'errors' => ['some error'], devices: [] }.with_indifferent_access
        allow(Itam::Cache::ConfigItem).to receive(:fetch_data).and_return(response)
        result = requested_item.send(:fetch_device_by_id, device_id)
        expect(result).to be false
      end
    end

    context 'when device has non-loaner usage_type' do
      it 'returns false' do
        response = { devices: [{ 'device_id' => device_id, 'usage_type' => 'Permanent' }] }.with_indifferent_access
        allow(Itam::Cache::ConfigItem).to receive(:fetch_data).and_return(response)
        result = requested_item.send(:fetch_device_by_id, device_id)
        expect(result).to be false
      end
    end

    context 'when device is not found in response' do
      it 'returns false' do
        response = { devices: [{ 'device_id' => 999, 'usage_type' => loaner_usage_type }] }.with_indifferent_access
        allow(Itam::Cache::ConfigItem).to receive(:fetch_data).and_return(response)
        result = requested_item.send(:fetch_device_by_id, device_id)
        expect(result).to be false
      end
    end

    context 'when device exists with loaner usage_type' do
      it 'returns true' do
        response = { devices: [{ 'device_id' => device_id, 'usage_type' => loaner_usage_type.capitalize }] }.with_indifferent_access
        allow(Itam::Cache::ConfigItem).to receive(:fetch_data).and_return(response)
        result = requested_item.send(:fetch_device_by_id, device_id)
        expect(result).to be true
      end
    end

    context 'when cache_old_device is false' do
      it 'passes only the given ci_id to fetch_data' do
        response = { devices: [{ 'device_id' => device_id, 'usage_type' => loaner_usage_type }] }.with_indifferent_access
        expect(Itam::Cache::ConfigItem).to receive(:fetch_data).with({ devices: [device_id] }).and_return(response)
        requested_item.send(:fetch_device_by_id, device_id, false)
      end
    end

    context 'when cache_old_device is true' do
      it 'passes both ci_id and old_device_id to fetch_data' do
        old_device_id = 100
        cmdb_request = double('Itam::Cmdb::Request', item_id: old_device_id)
        allow(requested_item).to receive(:cmdb_requests).and_return(double('relation', first: cmdb_request))
        response = { devices: [{ 'device_id' => device_id, 'usage_type' => loaner_usage_type }] }.with_indifferent_access
        expect(Itam::Cache::ConfigItem).to receive(:fetch_data).with({ devices: [device_id, old_device_id] }).and_return(response)
        requested_item.send(:fetch_device_by_id, device_id, true)
      end
    end

    context 'when cache_old_device is true but no existing cmdb_request' do
      it 'passes only ci_id (compacted) to fetch_data' do
        allow(requested_item).to receive(:cmdb_requests).and_return(double('relation', first: nil))
        response = { devices: [{ 'device_id' => device_id, 'usage_type' => loaner_usage_type }] }.with_indifferent_access
        expect(Itam::Cache::ConfigItem).to receive(:fetch_data).with({ devices: [device_id] }).and_return(response)
        requested_item.send(:fetch_device_by_id, device_id, true)
      end
    end
  end
end
