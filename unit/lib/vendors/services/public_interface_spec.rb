# frozen_string_literal: true

require "#{ROOT}/lib/vendors/services/public_interface"

RSpec.describe Vendors::Services::PublicInterface, type: :unit do
  subject(:service) { described_class.new }

  let(:account) { double('Account') }
  let(:vendors_rel) { double('VendorsRelation') }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:itil_vendors).and_return(vendors_rel)
  end

  describe '#vendors_name_by_id' do
    it 'returns id=>name map for given vendor ids' do
      expect(vendors_rel).to receive(:where).with(id: [3]).and_return(vendors_rel)
      expect(vendors_rel).to receive(:pluck).with(:id, :name).and_return([[3, 'V']])
      expect(service.vendors_name_by_id([3])).to eq({ 3 => 'V' })
    end
  end

  describe '#load_vendors' do
    it 'loads from Account.current.itil_vendors with where id: item_ids' do
      expect(vendors_rel).to receive(:where).with(id: [5]).and_return(:rel)
      expect(service.send(:load_vendors, item_ids: [5])).to eq(:rel)
    end
  end
end
