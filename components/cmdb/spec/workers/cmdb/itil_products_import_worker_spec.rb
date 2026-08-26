# frozen_string_literal: true

# spec/workers/cmdb/itil_products_import_worker_spec.rb
require 'rails_helper'

RSpec.describe Cmdb::ItilProductsImportWorker, type: :worker do
  setup :activate_authlogic
  include Cmdb::VendorHelper
  include Cmdb::ProductHelper

  let(:fields) { { name: 0, manufacturer: 1, description: 2, ci_type: 3, depreciation_type: 4, status: 5, mode_of_procurement: 6 } }
  let(:params) { { user_id: @agent.id, products: { fields: fields } } }
  let(:worker) { described_class.new(params) }
  let(:vendor) { create_itil_vendor }
  let(:product) { create_itil_product({}, vendor.id) }

  before_all do
    RequestStore.clear!
  end

  before(:each) do
    @account.reload
    login_admin
    worker.instance_variable_set(:@account, @account)
  end

  describe '#save_item' do
    it 'updates the existing product' do
      worker.instance_variable_set(:@data_hash, {
        name: product.name,
        manufacturer: 'Dell',
        description: 'New Description',
        ci_type: @account.ci_types.hardware,
        mode_of_procurement: 'Both',
        status: 'In Production',
        depreciation_type: @account.cmdb_depreciations.first.name
      })
      worker.send(:save_item)
      expect(product.reload.manufacturer).to eq('Dell')
      expect(product.description).to eq('New Description')
      expect(product.description_html).to eq('<div>New Description</div>')
    end

    it 'updates the existing product with a default status' do
      worker.instance_variable_set(:@data_hash, {
        name: product.name,
        ci_type: OpenStruct.new(id: product.ci_type_id),
        manufacturer: 'Dell',
        description: 'New Description',
        status: nil, # Ensure status is nil
        mode_of_procurement: Itil::Product::MODE_OPTIONS.last,
        depreciation_type: @account.cmdb_depreciations.first.name
      })
      worker.send(:save_item)
      expect(product.reload.manufacturer).to eq('Dell')
      expect(product.description).to eq('New Description')
      expect(product.status).to eq(Itil::Product::STATUS_OPTIONS.first[1])
    end

    it 'creates a new product if it does not exist' do
      worker.instance_variable_set(:@data_hash, {
        name: 'New Product',
        manufacturer: 'New Manufacturer',
        description: 'New Description',
        status: Itil::Product::STATUS_OPTIONS.first,
        ci_type: @account.ci_types.hardware,
        mode_of_procurement: 'Buy',
        depreciation_type: @account.cmdb_depreciations.first.name
      })
      worker.send(:save_item)
      new_product = account.itil_products.find_by(name: 'New Product')
      expect(new_product).not_to be_nil
      expect(new_product.manufacturer).to eq('New Manufacturer')
      expect(new_product.description).to eq('New Description')
      expect(new_product.description_html).to eq('<div>New Description</div>')
    end

    it 'handles exceptions during save_item' do
      allow(@account.itil_products).to receive(:find_by).and_raise(StandardError.new('Test exception'))
      worker.instance_variable_set(:@data_hash, {
        name: 'New Product',
        manufacturer: 'New Manufacturer',
        description: 'New Description',
        status: Itil::Product::STATUS_OPTIONS.first,
        ci_type: @account.ci_types.hardware,
        mode_of_procurement: Itil::Product::MODE_OPTIONS.last,
        depreciation_type: @account.cmdb_depreciations.first.name
      })
      expect { worker.send(:save_item) }.to_not raise_error
    end
  end
end
