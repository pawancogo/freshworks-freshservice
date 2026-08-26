# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Modules::ProductConfiguration do
  let(:account) { Account.current }
  let(:product_vendors) { [] }
  let(:product) { FactoryBot.build(:itil_product, product_vendors: product_vendors, id: 42) }
  let(:model) do
    m = FactoryBot.build(:itil_product, name: 'TestProduct')
    allow(m).to receive(:id).and_return(43)
    m
  end
  let(:model_hash) do
    {
      name: 'TestProduct',
      product_vendors: [{ vendor_api_name: 'vendor1', name: 'bar' }],
      ci_type_api_name: 'ci_type',
      depreciation_api_name: 'depr'
    }
  end
  let(:api_name) { 'api_name' }
  let(:import_options) { { some: 'option' } }
  let(:subject) { described_class.new }

  before do
    allow(Cmdb::ProductBlueprint).to receive(:render_as_hash)
                                       .with(model, view: :config_export)
    allow(model).to receive(:id).and_return(43)
    allow(subject).to receive(:resolve).and_return(1)
    allow(product).to receive(:assign_attributes)
    allow(product).to receive(:save!).and_return(true)
    allow(subject).to receive(:import_result)
    allow(subject).to receive(:import_product_vendors)
    allow(product).to receive(:ci_type_id=)
    allow(product).to receive(:depreciation_id=)
  end

  describe '#scoper' do
    it 'returns itil_products with product_vendors included' do
      allow(Account).to receive_message_chain(:current, :itil_products)
                          .and_return(double(includes: double(new: product)))
      expect(Account).to receive_message_chain(:current, :itil_products, :includes)
                           .with(:product_vendors)
      subject.scoper
    end
  end

  describe '#export' do
    it 'calls render_as_hash with correct params' do
      expect(Cmdb::ProductBlueprint).to receive(:render_as_hash)
                                          .with(model, view: :config_export)
      subject.export(model)
    end
  end

  describe '#import' do
    it 'creates a new product if product is nil' do
      allow(Account).to receive_message_chain(:current, :itil_products)
                          .and_return(double(includes: double(new: product)))
      expect(subject).to receive(:scoper).and_call_original
      expect(product).to receive(:assign_attributes)
                           .with(hash_including(name: 'TestProduct'))
      expect(product).to receive(:save!)
      expect(subject).to receive(:import_product_vendors)
      expect(subject).to receive(:import_result).with(:completed, product)
      subject.import(nil, api_name, model_hash.dup, import_options)
    end

    it 'assigns resolved ci_type_id and depreciation_id' do
      expect(product).to receive(:ci_type_id=).with(1)
      expect(product).to receive(:depreciation_id=).with(1)
      subject.import(product, api_name, model_hash.dup, import_options)
    end

    it 'removes :product_vendors, :ci_type_api_name, and :depreciation_api_name from model_hash' do
      expect(product).to receive(:assign_attributes)
                           .with(hash_excluding(:product_vendors, :ci_type_api_name, :depreciation_api_name))
      subject.import(product, api_name, model_hash.dup, import_options)
    end

    it 'handles empty product_vendors gracefully' do
      model_hash_no_vendors = model_hash.dup.tap { |h| h[:product_vendors] = [] }
      expect(subject).to receive(:import_product_vendors).with(product, [])
      subject.import(product, api_name, model_hash_no_vendors, import_options)
    end
  end

  describe '#import_product_vendors' do
    let(:product_vendors) { [] }
    let(:product_vendor_hash) { { vendor_api_name: 'vendor1', name: 'bar' } }
    let(:vendor_id) { 123 }
    let(:product_vendor) { double('ProductVendor') }

    before do
      allow(subject).to receive(:resolve).with(:VendorConfiguration, 'vendor1')
                                         .and_return(vendor_id)
      allow(product).to receive_message_chain(:product_vendors, :find_or_initialize_by)
                          .with(vendor_id: vendor_id).and_return(product_vendor)
      allow(product_vendor).to receive(:assign_attributes)
      allow(product_vendor).to receive(:save!)
      allow(subject).to receive(:import_product_vendors).and_call_original
    end

    it 'imports each product vendor and assigns attributes' do
      expect(product_vendor).to receive(:assign_attributes).with({ name: 'bar' })
      expect(product_vendor).to receive(:save!)
      subject.send(:import_product_vendors, product, [product_vendor_hash.dup])
    end

    it 'handles empty product_vendors array gracefully' do
      expect { subject.send(:import_product_vendors, product, []) }.not_to raise_error
    end
  end

  describe '#construct_hyperlink' do
    it 'returns the correct product URL' do
      expect(subject.send(:construct_hyperlink, product)).to eq('/itil/products/42')
    end
  end

  describe '#fallback_url' do
    it 'returns the fallback URL' do
      expect(subject.send(:fallback_url, 123)).to eq('/itil/products')
    end
  end
end
