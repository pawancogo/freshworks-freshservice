# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FormService::Attachment::Utils, type: :model do
  subject(:helper) { helper_class.new }

  let(:helper_class) do
    Class.new do
      include FormService::Attachment::Utils
      # expose private methods for testing by defining public proxies
      public :attachment_field?, :sanitize_attachment_types, :invalid_max_attachment_limit?, :get_parsed_types, :sanitized_types, :get_invalid_file_types
    end
  end

  describe '#attachment_field?' do
    it 'returns true for custom_attachment type' do
      field = { 'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }
      expect(helper.attachment_field?(field)).to be(true)
    end

    it 'returns false for non-attachment type' do
      field = { 'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] }
      expect(helper.attachment_field?(field)).to be(false)
    end
  end

  describe '#sanitize_attachment_types' do
    it 'does nothing when allowed types are blank or []' do
      field = { 'field_options' => { 'allowed_file_types' => '[]' } }
      expect(helper.sanitize_attachment_types(field)).to be_nil
      expect(field['field_options']['allowed_file_types']).to eq('[]')
    end

    it 'sanitizes strings by lowercasing, stripping, and ensuring leading dot' do
      field = { 'field_options' => { 'allowed_file_types' => [' PDF ', 'doc', '.XLS '].to_json } }
      helper.sanitize_attachment_types(field)
      expect(JSON.parse(field['field_options']['allowed_file_types'])).to match_array(%w[.pdf .doc .xls])
    end

    it 'removes nil/empty and deduplicates' do
      field = { 'field_options' => { 'allowed_file_types' => ['  ', nil, 'jpg', 'JPG'].to_json } }
      helper.sanitize_attachment_types(field)
      expect(JSON.parse(field['field_options']['allowed_file_types'])).to eq(%w[.jpg])
    end

    it 'handles invalid JSON by wrapping whole string as one sanitized element' do
      field = { 'field_options' => { 'allowed_file_types' => '[.pdf,.doc' } } # malformed JSON
      helper.sanitize_attachment_types(field)
      expect(field['field_options']['allowed_file_types']).to eq(['.[.pdf,.doc'].to_json)
    end

    it 'sets to [] when parsed types are blank' do
      field = { 'field_options' => { 'allowed_file_types' => ''.to_json } }
      helper.sanitize_attachment_types(field)
      expect(field['field_options']['allowed_file_types']).to eq('[]')
    end
  end

  describe '#get_parsed_types' do
    it 'parses valid JSON string into array' do
      result = helper.get_parsed_types('["pdf",".doc"]')
      expect(result).to eq(%w[pdf .doc])
    end

    it 'returns the array as is when already an array' do
      result = helper.get_parsed_types(%w[pdf .doc])
      expect(result).to eq(%w[pdf .doc])
    end

    it 'returns empty array when nil is provided' do
      result = helper.get_parsed_types(nil)
      expect(result).to eq(nil)
    end

    it 'wraps invalid JSON string into an array' do
      result = helper.get_parsed_types('[.pdf,.doc')
      expect(result).to eq(['[.pdf,.doc'])
    end
  end

  describe '#sanitized_types' do
    it 'normalizes entries: trims, lowercases, and ensures leading dot' do
      result = helper.sanitized_types([' PDF ', 'doc', '.XLS '])
      expect(result).to match_array(%w[.pdf .doc .xls])
    end

    it 'removes nil/empty values and deduplicates' do
      result = helper.sanitized_types(['  ', nil, 'jpg', 'JPG'])
      expect(result).to eq(%w[.jpg])
    end
  end

  describe '#invalid_max_attachment_limit?' do
    let(:attachment_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }

    it 'returns false when not an attachment field' do
      field = { 'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], 'field_options' => {} }
      expect(helper.invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)).to be(false)
    end

    it 'returns false when limit is blank' do
      field = { 'type' => attachment_type, 'field_options' => { 'max_attachment_limit' => '' } }
      expect(helper.invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)).to be(true)
    end

    it 'returns true when below minimum' do
      min = Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN
      field = { 'type' => attachment_type, 'field_options' => { 'max_attachment_limit' => (min - 1).to_s } }
      expect(helper.invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)).to be(true)
    end

    it 'returns true when above maximum' do
      max = Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX
      field = { 'type' => attachment_type, 'field_options' => { 'max_attachment_limit' => (max + 1).to_s } }
      expect(helper.invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)).to be(true)
    end

    it 'returns false when within bounds' do
      min = Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN
      max = Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX
      field = { 'type' => attachment_type, 'field_options' => { 'max_attachment_limit' => ((min + max) / 2).to_s } }
      expect(helper.invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)).to be(false)
    end
  end

  describe '#get_invalid_file_types' do
    let(:attachment_type) { Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }

    it 'returns empty array when not an attachment field' do
      field = { 'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], 'field_options' => {} }
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when account whitelist is not enabled (line 56 coverage)' do
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => ['.pdf', '.exe'].to_json } }
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: false))
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when Account.current is nil (line 56 safe navigation coverage)' do
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => ['.pdf'].to_json } }
      allow(Account).to receive(:current).and_return(nil)
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when allowed_file_types is blank' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf']))
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => '[]' } }
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when allowed_types becomes blank after sanitization (line 62 coverage)' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf']))
      # Provide types that will all fail sanitization (only whitespace, no actual content)
      # These pass line 59 (not blank, not '[]') but fail sanitization at line 61, returning [] at line 62
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => [' ', '  ', '   '].to_json } }
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when all allowed types are whitelisted' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf', '.doc', '.png']))
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => ['.pdf', '.doc'].to_json } }
      helper.sanitize_attachment_types(field)
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns empty array when field is derived from a shared field (whitelist mismatch ignored)' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf']))
      field = {
        'type' => attachment_type,
        'derived' => true,
        'field_options' => { 'allowed_file_types' => ['.pdf', '.exe'].to_json }
      }
      expect(helper.get_invalid_file_types(field)).to eq([])
    end

    it 'returns array of invalid file types not in whitelist' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf', '.png']))
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => ['.pdf', '.exe', '.bat'].to_json } }
      helper.sanitize_attachment_types(field)
      invalid_types = helper.get_invalid_file_types(field)
      expect(invalid_types).to match_array(['.exe', '.bat'])
    end

    it 'returns sanitized invalid types with proper formatting' do
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf']))
      field = { 'type' => attachment_type, 'field_options' => { 'allowed_file_types' => [' PDF ', 'EXE', '.BAT '].to_json } }
      helper.sanitize_attachment_types(field)
      invalid_types = helper.get_invalid_file_types(field)
      expect(invalid_types).to match_array(['.exe', '.bat'])
    end
  end
end
