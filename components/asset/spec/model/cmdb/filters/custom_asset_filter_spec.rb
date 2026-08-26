# frozen_string_literal: true
describe 'Cmdb::Filters::CustomAssetFilter' do

  describe 'construct_query_params' do
    let(:custom_asset_filter) { Cmdb::Filters::CustomAssetFilter.new }

    it 'sets order clause based on field column when select method is not present' do
      allow(custom_asset_filter).to receive(:some_column_select).and_return(nil)
      custom_asset_filter.instance_variable_set(:@filter_fields_to_select, [{ name: 'some_order', column: 'some_column', join: 'product' }])
      custom_asset_filter.instance_variable_set(:@order, 'some_order')
      custom_asset_filter.construct_query_params
      expect(custom_asset_filter.instance_variable_get(:@order_clause)).to eq({ Arel.sql('some_column') => custom_asset_filter.instance_variable_get(:@order_type) })
    end

    it 'sets order clause based on product name column when select method has multiple columns' do
      allow(custom_asset_filter).to receive(:some_column_select).and_return('some_table.some_column as some_alias, some_table.id as some_id')
      custom_asset_filter.instance_variable_set(:@filter_fields_to_select, [{ name: 'some_order', column: 'some_column', join: 'product' }])
      custom_asset_filter.instance_variable_set(:@order, 'some_order')
      custom_asset_filter.construct_query_params
      expect(custom_asset_filter.instance_variable_get(:@order_clause)).to eq({ Arel.sql('some_alias') => custom_asset_filter.instance_variable_get(:@order_type) })
    end

    it 'sets order clause based on field name when column is not present' do
      custom_asset_filter.instance_variable_set(:@filter_fields_to_select, [{ name: 'some_order', join: 'product', association: 'some_association'}])
      custom_asset_filter.instance_variable_set(:@order, 'some_order')
      custom_asset_filter.construct_query_params
      expect(custom_asset_filter.instance_variable_get(:@order_clause)).to eq({ Arel.sql('some_order') => custom_asset_filter.instance_variable_get(:@order_type) })
    end
  end
end
