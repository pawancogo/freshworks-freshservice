# frozen_string_literal: true

require "#{ROOT}/lib/config_items/services/public_interface"

RSpec.describe ConfigItems::Services::PublicInterface, type: :unit do
  subject(:service) { described_class.new }

  let(:account) { double('Account') }
  let(:config_items_rel) { double('ConfigItemsRelation') }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:config_items).and_return(config_items_rel)
  end

  describe '#config_items_name_by_id' do
    it 'returns id=>name map for given item ids' do
      expect(config_items_rel).to receive(:where).with(id: [1, 2]).and_return(config_items_rel)
      expect(config_items_rel).to receive(:pluck).with(:id, :name).and_return([[1, 'A'], [2, 'B']])
      expect(service.config_items_name_by_id([1, 2])).to eq({ 1 => 'A', 2 => 'B' })
    end
  end

  describe '#load_config_items' do
    it 'loads from Account.current.config_items with where id: item_ids' do
      expect(config_items_rel).to receive(:where).with(id: [3]).and_return(:rel)
      expect(service.send(:load_config_items, item_ids: [3])).to eq(:rel)
    end
  end
end
