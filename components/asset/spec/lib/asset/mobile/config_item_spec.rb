# frozen_string_literal: true
RSpec.describe Asset::Mobile::ConfigItem do
  include Asset::Mobile::ConfigItem

  subject do
    Class.new.include(described_class)
  end

  before do
    allow_any_instance_of(Asset::Mobile::ConfigItem).to receive(:current_account).and_return(Account.first)
  end

  describe '#item_props' do
    it 'returns an array of hashes with the correct structure' do
      result = subject.new.item_props

      expect(result).to be_an(Array)
      expect(result).not_to be_empty

      result.each do |field|
        expect(field).to have_key(:item_field)
        item_field = field[:item_field]
        expect(item_field).to be_a(Hash)
        expect(item_field).to include(:dom_type, :field_name, :field_type, :label, :required)
      end
    end

    it 'includes specific fields with expected values' do
      result = subject.new.item_props

      display_name_field = result.find { |field| field[:item_field][:field_name] == 'name' }
      expect(display_name_field).not_to be_nil
      expect(display_name_field[:item_field][:label]).to eq('Display Name')
      expect(display_name_field[:item_field][:required]).to be true
    end
  end
end
