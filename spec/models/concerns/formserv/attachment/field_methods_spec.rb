# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Formserv::Attachment::FieldMethods, type: :model do
  class DummyForm
    attr_accessor :fields, :attachment_fields

    def initialize(fields: [], attachment_fields: [])
      @fields = fields
      @attachment_fields = attachment_fields
    end

    # Mimic real form's API used by FieldMethods
    def flat_fields
      @fields.flat_map { |f| f.respond_to?(:fields) ? f.fields : f }
    end
  end

  class SectionField
    attr_reader :fields

    def initialize(fields = [])
      @fields = fields
    end

    def attachment_field?
      false
    end
  end

  class AttachmentFieldDouble
    attr_reader :column_name

    def initialize(column_name)
      @column_name = column_name
    end
  end

  class DummyField
    include ActiveModel::Model
    include ActiveModel::Validations
    include ActiveModel::Callbacks
    define_model_callbacks :save
    include Formserv::Attachment::FieldMethods

    attr_accessor :type, :label, :id, :name, :deleted, :field_options

    LEGACY_FIELD_TYPE_KEYS_BY_TOKEN = { custom_attachment: 'attachment' }
    ATTACHMENT_FIELD_LIMIT = 10
    ATTACHMENT_COL_PREFIX = 'attachment_ri_'.freeze

    def initialize(type: 'attachment', label: 'Attachment', parent_form: nil, deleted: false, field_options: {})
      @type = type
      @label = label + Faker::Lorem.sentence
      @name = @label.to_s.downcase.gsub(/\s+/, '_')
      @parent_form = parent_form
      @deleted = deleted
      @field_options = field_options
    end
  end

  describe '#attachment_fields_slots' do
    it 'returns 10 slots with default prefix' do
      field = DummyField.new
      expect(field.attachment_fields_slots.first).to eq('attachment_ri_01')
      expect(field.attachment_fields_slots.last).to eq('attachment_ri_10')
      expect(field.attachment_fields_slots.length).to eq(10)
    end

    it 'respects ATTACHMENT_FIELD_LIMIT and ATTACHMENT_COL_PREFIX overrides' do
      klass = Class.new do
        include ActiveModel::Model
        include ActiveModel::Validations
        include ActiveModel::Callbacks
        define_model_callbacks :save

        attr_accessor :type, :id

        def initialize
          @type = 'attachment'
        end
      end

      klass.const_set(:ATTACHMENT_FIELD_LIMIT, 3)
      klass.const_set(:ATTACHMENT_COL_PREFIX, 'file_'.freeze)
      klass.const_set(:LEGACY_FIELD_TYPE_KEYS_BY_TOKEN, { custom_attachment: 'attachment' })
      klass.include Formserv::Attachment::FieldMethods

      field = klass.new
      expect(field.attachment_fields_slots).to eq(%w[file_01 file_02 file_03])
    end

    it 'falls back to DEFAULT_ATTACHMENT_FIELD_LIMIT and DEFAULT_ATTACHMENT_COL_PREFIX when not overridden' do
      default_klass = Class.new do
        include ActiveModel::Model
        include ActiveModel::Validations
        include ActiveModel::Callbacks
        define_model_callbacks :save

        attr_accessor :type, :id

        def initialize
          @type = 'attachment'
        end
      end

      default_klass.const_set(:LEGACY_FIELD_TYPE_KEYS_BY_TOKEN, { custom_attachment: 'attachment' })
      default_klass.include Formserv::Attachment::FieldMethods

      field = default_klass.new
      slots = field.attachment_fields_slots

      expect(slots.length).to eq(
        Formserv::Attachment::FieldMethods::DEFAULT_ATTACHMENT_FIELD_LIMIT
      )
      expect(slots.first).to eq(
        "#{Formserv::Attachment::FieldMethods::DEFAULT_ATTACHMENT_COL_PREFIX}01"
      )
    end
  end

  describe '#compute_attachment_column' do
    it 'returns first unused slot' do
      used = %w[attachment_ri_01 attachment_ri_03]
      form = DummyForm.new(
        attachment_fields: used.map { |c| AttachmentFieldDouble.new(c) }
      )

      field = DummyField.new(parent_form: form)
      expect(field.compute_attachment_column).to eq('attachment_ri_02')
    end
  end

  describe '#attachment_field?' do
    it 'returns true when type matches custom_attachment mapping' do
      expect(DummyField.new(type: 'attachment').attachment_field?).to be(true)
    end

    it 'returns false for other types' do
      expect(DummyField.new(type: 'text').attachment_field?).to be(false)
    end
  end

  describe '#new_attachment_field?' do
    it 'returns true when attachment field and id is blank' do
      field = DummyField.new(type: 'attachment')
      field.id = nil
      expect(field.new_attachment_field?).to be(true)
    end

    it 'returns true for section child when id present and new field exists under section' do
      field = DummyField.new(type: 'attachment')
      field.id = 123
      allow(field).to receive(:new_attachment_field_exist?).and_return(true)
      allow(field).to receive(:root_field).and_return(double(field_options: { 'section_info' => [true] }))
      expect(field.new_attachment_field?).to be(true)
    end

    it 'returns false when not an attachment field or conditions not met' do
      non_attachment = DummyField.new(type: 'text')
      non_attachment.id = nil
      expect(non_attachment.new_attachment_field?).to be(false)

      field = DummyField.new(type: 'attachment')
      field.id = 456
      allow(field).to receive(:new_attachment_field_exist?).and_return(false)
      allow(field).to receive(:root_field).and_return(double(field_options: {}))
      expect(field.new_attachment_field?).to be(false)
    end
  end

  describe '#attachment_field_limit' do
    it 'adds error when unique attachment count >= limit (10)' do
      top_level = Array.new(5) { DummyField.new(type: 'attachment') }
      i = 0
      while i < top_level.length
        top_level[i].name = "att_top_#{i}"
        i += 1
      end
      nested = Array.new(5) { DummyField.new(type: 'attachment') }
      j = 0
      while j < nested.length
        nested[j].name = "att_nested_#{j}"
        j += 1
      end
      section = SectionField.new(nested)
      form = DummyForm.new(fields: top_level + [section])

      field = DummyField.new(parent_form: form, label: 'Attachment')
      field.attachment_field_limit
      expect(field.errors[field.label.to_sym]).to include('Max custom fields reached')
    end

    it 'does not add error when unique attachment count below limit' do
      top_level = Array.new(3) { DummyField.new(type: 'attachment') }
      i = 0
      while i < top_level.length
        top_level[i].name = "att_top_#{i}"
        i += 1
      end
      nested = Array.new(3) { DummyField.new(type: 'attachment') }
      j = 0
      while j < nested.length
        nested[j].name = "att_nested_#{j}"
        j += 1
      end
      section = SectionField.new(nested)
      form = DummyForm.new(fields: top_level + [section])

      field = DummyField.new(parent_form: form, label: 'Attachment')
      field.attachment_field_limit
      expect(field.errors).to be_empty
    end

    it 'counts unique names only (duplicates not overcounted)' do
      # Build 9 unique top-level attachment fields
      top_level = Array.new(9) { DummyField.new(type: 'attachment') }
      i = 0
      while i < top_level.length
        top_level[i].name = "att_#{i + 1}"
        i += 1
      end
      # Build a section with one child attachment that duplicates an existing name
      dup_child = DummyField.new(type: 'attachment')
      dup_child.name = top_level.first.name
      section = SectionField.new([dup_child])
      form = DummyForm.new(fields: top_level + [section])

      field = DummyField.new(parent_form: form, label: 'Attachment')
      field.attachment_field_limit
      expect(field.errors).to be_empty
    end

    it 'adds error when exactly at limit with no deleted fields' do
      top_level = Array.new(10) { DummyField.new(type: 'attachment', deleted: false) }
      i = 0
      while i < top_level.length
        top_level[i].name = "att_#{i}"
        i += 1
      end
      form = DummyForm.new(fields: top_level)
      field = DummyField.new(parent_form: form, label: 'TestAttachment')
      field.attachment_field_limit
      expect(field.errors[field.label.to_sym]).to include('Max custom fields reached')
    end

    it 'does not count non-attachment fields toward the limit' do
      non_attachment = DummyField.new(type: 'text')
      non_attachment.name = 'cf_text_1'
      # 10 attachment fields + 5 non-attachment fields -> only attachments count
      attachments = Array.new(10) { DummyField.new(type: 'attachment') }
      i = 0
      while i < attachments.length
        attachments[i].name = "att_#{i}"
        i += 1
      end
      form = DummyForm.new(fields: attachments + [non_attachment])
      field = DummyField.new(parent_form: form, label: 'Attachment')
      field.attachment_field_limit
      expect(field.errors[field.label.to_sym]).to include('Max custom fields reached')
    end
  end

  describe '#new_attachment_field_exist?' do
    it 'returns false when column_name exists in existing_attachment_fields' do
      parent_form = double(existing_attachment_fields: { 'attachment_ri_01' => true })
      field = DummyField.new(type: 'attachment', parent_form: parent_form)
      allow(field).to receive(:column_name).and_return('attachment_ri_01')
      expect(field.send(:new_attachment_field_exist?)).to be(false)
    end

    it 'returns true when column_name not present in existing_attachment_fields' do
      parent_form = double(existing_attachment_fields: { 'attachment_ri_02' => true })
      field = DummyField.new(type: 'attachment', parent_form: parent_form)
      allow(field).to receive(:column_name).and_return('attachment_ri_01')
      expect(field.send(:new_attachment_field_exist?)).to be(true)
    end
  end

  describe '#find_existing_attachment_fields' do
    it 'delegates to parent_form.existing_attachment_fields' do
      map = { 'attachment_ri_01' => true, 'attachment_ri_02' => true }
      parent_form = double(existing_attachment_fields: map)
      field = DummyField.new(type: 'attachment', parent_form: parent_form)
      expect(field.send(:find_existing_attachment_fields)).to eq(map)
    end
  end

  describe '#enrich_field_options_for_portal_api' do
    it 'sets allowed_file_types on field_opts when attachment field' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[]' })
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(false)
      field_opts = { 'other' => 'value' }
      result = field.enrich_field_options_for_portal_api(field_opts)
      expect(result['allowed_file_types']).to eq('[]')
      expect(result['other']).to eq('value')
    end

    it 'returns field_opts unchanged for non-attachment field' do
      field = DummyField.new(type: 'text', field_options: {})
      field_opts = { 'allowed_file_types' => 'x' }
      result = field.enrich_field_options_for_portal_api(field_opts)
      expect(result['allowed_file_types']).to eq('x')
    end
  end

  describe '#allowed_file_types_for_portal_api' do
    it 'returns field value as JSON string when allowed_file_types is present' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[".pdf", ".txt"]' })
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[".pdf",".txt"]')
    end

    it 'uses account whitelist when allowed_file_types is empty and account has whitelist' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[]' })
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
      allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.pdf', '.doc'])
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[".pdf",".doc"]')
    end

    it 'uses account whitelist when allowed_file_types is nil' do
      field = DummyField.new(type: 'attachment', field_options: {})
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
      allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.png'])
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[".png"]')
    end

    it 'returns empty array JSON when field empty and no account whitelist' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[]' })
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(false)
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[]')
    end

    it 'uses account whitelist array as JSON when allowed_file_types is empty' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[]' })
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
      allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.pdf', '.txt', '.png'])
      result = field.allowed_file_types_for_portal_api
      expect(JSON.parse(result)).to match_array(['.pdf', '.txt', '.png'])
    end

    it 'handles invalid JSON in allowed_file_types by treating as empty' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => 'not-json' })
      allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
      allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.csv'])
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[".csv"]')
    end
  end

  describe 'allowed_file_types_for_portal_api (no normalization)' do
    it 'returns stored value as JSON without normalizing' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '[".doc"]' })
      result = field.allowed_file_types_for_portal_api
      expect(result).to eq('[".doc"]')
    end

    it 'returns parsed array as JSON when present' do
      field = DummyField.new(type: 'attachment', field_options: { 'allowed_file_types' => '["PDF", "TXT"]' })
      result = field.allowed_file_types_for_portal_api
      expect(JSON.parse(result)).to eq(%w[PDF TXT])
    end
  end
end
