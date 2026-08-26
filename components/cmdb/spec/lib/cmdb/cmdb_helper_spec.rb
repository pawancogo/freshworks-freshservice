# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Cmdb::CmdbHelper do
  include Cmdb::CmdbTestHelper
  include Cmdb::CmdbHelper

  before_all do
    aws_vm_type = @account.ci_types.where('ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:aws_vm]).first
    instance_id_field = aws_vm_type.ci_type_fields.where('name = ?', "cd_instance_id_#{aws_vm_type.id}").first
    asset_name = Faker::Lorem.characters(number: 30)
    expected_choice = Faker::Lorem.characters(number: 30)
    Sidekiq::Testing.inline! { create_config_item({ ci_type_id: aws_vm_type.id, name: asset_name, from_cloud_discovery: true, level_field_attributes: { instance_id_field.name => expected_choice } }) }
    @asset = @account.config_items.last
  end

  describe 'cloud actions support validation' do
    it 'should return true if cloud actions feature is disabled' do
      @account.enable_itam_deprecated_cloud_actions!
      @asset.author_type = Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR
      expect(cloud_take_action_supported(@asset)).to be_eql(true)
    end

    it 'should return false if cloud actions feature is disabled' do
      @account.clear_itam_deprecated_cloud_actions!
      expect(cloud_take_action_supported(@asset)).to be_eql(false)
    end
  end

  describe 'validate fetch lookup field methods' do
    before do
      @account.enable_itam_asset_custom_lookup!
      @laptop_type = @account.ci_types.where('ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:laptop]).first
      @custom_field = create_ci_type_field({
                                             ci_type_id: "#{@laptop_type.id}",
                                             col_type: 'dropdown',
                                             field_type: 'custom_lookup',
                                             table_name: 'cmdb_ci_level_2_fields',
                                             column_name: 'lf_bigint_ci_01',
                                             field_options: { "data_source": "3", "conditions": [] },
                                             required: true
                                           })
      @custom_bo_field = create_ci_type_field({
                                                ci_type_id: "#{@laptop_type.id}",
                                                col_type: 'dropdown',
                                                field_type: 'custom_lookup',
                                                table_name: 'cmdb_ci_level_2_fields',
                                                column_name: 'lf_bigint_ci_02',
                                                field_options: { "data_source": 'bo_1', "conditions": [] },
                                                required: false
                                              })
    end

    describe 'get_value_by_lookup_field behavior with a value' do
      context 'when field value is nil or blank' do
        it 'does not call get_source_values and returns nil' do
          [nil, ''].each do |value|
            expect(self).not_to receive(:get_source_values)
            result = get_value_by_lookup_field(@custom_field, value)
            expect(result).to be_nil
          end
        end
      end

      context 'when field value is valid' do

        it 'returns nil for a business object data source with a given field value' do
          result = get_value_by_lookup_field(@custom_bo_field, 1)
          expect(result).to be_nil
        end
      end
    end

    describe 'get_value_by_lookup_field_name behavior with a value' do
      context 'when field value is nil or blank' do
        it 'does not call get_source_values and returns nil' do
          [nil, ''].each do |value|
            expect(self).not_to receive(:get_source_values)
            result = get_value_by_lookup_field_name(@custom_field, value)
            expect(result).to be_nil
          end
        end
      end

    end

    describe 'get_names_by_lookup_field_name behavior with a list of values' do
      context 'when field value is nil or blank' do
        it 'does not call get_source_values and returns nil' do
          invalid_values = [nil, [], [nil], ['']]
          invalid_values.each do |value|
            expect(self).not_to receive(:get_source_values)
            results = get_names_by_lookup_field_name(@custom_field, value)
            expect(results).to be_nil
          end
        end
      end

      context 'when field value is for a business object data source' do
        it 'returns empty list' do
          results = get_names_by_lookup_field_name(@custom_bo_field.name, [1])
          expect(results).to be_empty
        end
      end
    end
  end

  describe 'fetch_products method' do
    include Cmdb::ProductHelper

    before do
      @product1 = create_itil_product({ name: 'Test Product 1' })
      @product2 = create_itil_product({ name: 'Test Product 2' })
      @product3 = create_itil_product({ name: 'Test Product 3' })
    end

    context 'when prod_ids is blank' do
      it 'returns an empty array when prod_ids is nil' do
        expect(fetch_products(nil)).to eq([])
      end

      it 'returns an empty array when prod_ids is an empty array' do
        expect(fetch_products([])).to eq([])
      end
    end

    context 'when prod_ids contains valid IDs' do
      it 'returns the corresponding products for a single ID' do
        result = fetch_products([@product1.id])
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result.first.id).to eq(@product1.id)
        expect(result.first.name).to eq('Test Product 1')
      end

      it 'returns all corresponding products for multiple IDs' do
        result = fetch_products([@product1.id, @product2.id, @product3.id])
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
        expect(result.map(&:id)).to match_array([@product1.id, @product2.id, @product3.id])
      end

      it 'returns products in the correct order based on the query' do
        # Testing specific order of IDs
        result = fetch_products([@product3.id, @product1.id, @product2.id])
        # The result order should match the database query order, not necessarily the input array order
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
        expect(result.map(&:id).to_set).to eq([@product1.id, @product2.id, @product3.id].to_set)
      end
    end

    context 'when prod_ids contains invalid IDs' do
      it 'returns only the products with valid IDs and ignores non-existent ones' do
        non_existent_id = @product3.id + 999 # Assuming this ID doesn't exist
        result = fetch_products([@product1.id, non_existent_id, @product2.id])
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result.map(&:id)).to match_array([@product1.id, @product2.id])
      end

      it 'returns an empty array when all IDs are invalid' do
        non_existent_id1 = @product3.id + 999
        non_existent_id2 = @product3.id + 1000
        result = fetch_products([non_existent_id1, non_existent_id2])
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    context 'when sanitizing SQL condition' do
      it 'properly sanitizes the SQL condition' do
        expect(ActiveRecord::Base).to receive(:sanitize_sql_array).with(['id in (?)', [@product1.id]]).and_call_original
        fetch_products([@product1.id])
      end
    end
  end

  describe 'fetch_vendors method' do
    include Cmdb::VendorHelper

    it 'returns an empty array when vendor_ids is nil' do
      expect(fetch_vendors(nil)).to eq([])
    end

    it 'returns an empty array when vendor_ids is an empty array' do
      expect(fetch_vendors([])).to eq([])
    end

    it 'returns vendors based on vendor_ids' do
      vendor1 = create_itil_vendor
      vendor2 = create_itil_vendor
      result = fetch_vendors([vendor1.id, vendor2.id])
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
      expect(result.map(&:id)).to match_array([vendor1.id, vendor2.id])
    end
  end
end
