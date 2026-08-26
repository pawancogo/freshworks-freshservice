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

  describe '#get_lookup_field_value' do
    # Persist custom lookup fields via formserv (same pattern as sandbox/catalog specs).
    # ITAM data sources (10–13) require itam_powered_from_device42? at save time (ItemFormField#lookup_field_params).
    before(:each) do
      allow_any_instance_of(Catalog::Item).to receive(:include_fields).and_return(true)
      @item = create_service_item_with_location_lookup_fields(@category.id)
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @lookup_field = @requested_item.item.reload.lookup_fields.first
      @account.enable_itam_powered_from_device42!
    end

    after(:each) do
      @account.clear_itam_powered_from_device42!
    end

    context 'when lookup_field_hash is true' do
      it 'should include text key for ITAM lookup fields' do
        itam_data_source = 10 # itam_assets
        item = create_service_item(@category.id)
        lookup_field = build_lookup_field(:locations)[0]
        lookup_field[:field_options]['data_source'] = itam_data_source.to_s
        item.fields = [lookup_field]
        item.save!

        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
        itam_lookup_field = requested_item.item.reload.lookup_fields.first
        lookup_value_id = 123
        lookup_value_name = 'Test Asset'

        requested_item.requested_item_value_attributes = { itam_lookup_field.name => lookup_value_id }
        requested_item.save!

        allow(requested_item).to receive(:fetch_lookup_field_value).and_return(lookup_value_name)

        result = requested_item.get_lookup_field_value(itam_lookup_field, true)
        expect(result).to be_a(Hash)
        expect(result[:id]).to eql lookup_value_id
        expect(result[:name]).to eql lookup_value_name
        expect(result[:text]).to eql lookup_value_name
      end

      it 'should not include text key for non-ITAM lookup fields' do
        location = @account.cmdb_locations.last
        @requested_item.requested_item_value_attributes = { @lookup_field.name => location.id }
        @requested_item.save!

        result = @requested_item.get_lookup_field_value(@lookup_field, true)
        expect(result).to be_a(Hash)
        expect(result[:id]).to eql location.id
        expect(result[:name]).to eql location.name
        expect(result).not_to have_key(:text)
      end
    end
  end

  context 'service item without all custom fields' do
    before_all do
      @item = create_service_item(@category.id)
    end

    describe '#fulfilled_quantity' do
      let(:requested_item) { create_catalog_requested_item(@service_request.id, @item.id, 1) }

      context 'when itam_powered_from_device42 is enabled' do
        before do
          allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        end

        context 'when item is permanent' do
          it 'returns the count of fulfilled_devices' do
            allow(requested_item).to receive(:permanent?).and_return(true)
            fulfilled_devices_double = double('fulfilled_devices', size: 3)
            allow(requested_item).to receive(:fulfilled_devices).and_return(fulfilled_devices_double)

            expect(requested_item.fulfilled_quantity).to eq(3)
          end
        end

        context 'when item is not permanent (software)' do
          it 'returns the count of fulfilled_itam_software' do
            allow(requested_item).to receive(:permanent?).and_return(false)
            fulfilled_itam_software_double = double('fulfilled_itam_software', size: 2)
            allow(requested_item).to receive(:fulfilled_itam_software).and_return(fulfilled_itam_software_double)

            expect(requested_item.fulfilled_quantity).to eq(2)
          end
        end
      end

      context 'when itam_powered_from_device42 is disabled' do
        before do
          allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
        end

        context 'when item ci_type is consumable' do
          it 'returns the sum of fulfilled_items quantity' do
            ci_type_double = double('ci_type', is_consumable?: true)
            item_double = double('item', ci_type: ci_type_double)
            allow(requested_item).to receive(:item).and_return(item_double)
            fulfilled_items_double = double('fulfilled_items')
            allow(fulfilled_items_double).to receive(:sum).with(Cmdb::Request.quantity_field).and_return(10)
            allow(requested_item).to receive(:fulfilled_items).and_return(fulfilled_items_double)

            expect(requested_item.fulfilled_quantity).to eq(10)
          end
        end

        context 'when item is permanent and not consumable' do
          it 'returns the count of fulfilled_items' do
            ci_type_double = double('ci_type', is_consumable?: false)
            item_double = double('item', ci_type: ci_type_double)
            allow(requested_item).to receive(:item).and_return(item_double)
            allow(requested_item).to receive(:permanent?).and_return(true)
            fulfilled_items_double = double('fulfilled_items', size: 5)
            allow(requested_item).to receive(:fulfilled_items).and_return(fulfilled_items_double)

            expect(requested_item.fulfilled_quantity).to eq(5)
          end
        end

        context 'when item is software (not permanent and not consumable)' do
          it 'returns the count of fulfilled_software' do
            ci_type_double = double('ci_type', is_consumable?: false)
            item_double = double('item', ci_type: ci_type_double)
            allow(requested_item).to receive(:item).and_return(item_double)
            allow(requested_item).to receive(:permanent?).and_return(false)
            fulfilled_software_double = double('fulfilled_software', size: 4)
            allow(requested_item).to receive(:fulfilled_software).and_return(fulfilled_software_double)

            expect(requested_item.fulfilled_quantity).to eq(4)
          end
        end
      end
    end
  end

  context 'loaner requested item' do
    before_all do
      @loaner_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
    end

    describe '#loaner_stage_change' do
      context 'when itam_powered_from_device42 is enabled' do
        let(:requested_item) { create_catalog_requested_item(@service_request.id, @loaner_item.id, 1) }
        let(:device_id) { 123 }
        let(:devices_writer_double) { instance_double(Itam::Services::Cmdb::DevicesWriter) }
        let(:cmdb_request_double) { double('cmdb_request', item_id: device_id) }

        before(:each) do
          allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
          @account.features.hardware_asset_management.create
          allow(Itam::Services::Cmdb::DevicesWriter).to receive(:new).and_return(devices_writer_double)
          allow(devices_writer_double).to receive(:update)
        end

        after(:each) do
          @account.features.hardware_asset_management.destroy
        end

        it 'updates device state to In Use and the used by to requested_for when stage changes to delivered' do
          allow(requested_item).to receive_message_chain(:cmdb_requests, :devices, :first).and_return(cmdb_request_double)

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
          requested_item.save!

          expect(devices_writer_double).to have_received(:update).with(
            device_id,
            { body: { state: Itam::Constants::CI_STATES[1], user_id: requested_item.service_request.requested_for } }
          )
        end

        it 'updates device state to In Stock and the used by to nil when stage changes to returned' do
          allow(requested_item).to receive_message_chain(:cmdb_requests, :devices, :first).and_return(cmdb_request_double)
          requested_item.update!(stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered])

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:returned]
          requested_item.save!

          expect(devices_writer_double).to have_received(:update).with(
            device_id,
            { body: { state: Itam::Constants::CI_STATES[4], user_id: nil } }
          )
        end

        it 'destroys all cmdb_requests and cache the devices names for construction of activity when stage changes to cancelled' do
          mock_devices_response = [{device_id: device_id, name: Faker::Name.name}.with_indifferent_access]
          cmdb_requests_double = double('cmdb_requests', devices: [{item_id: device_id}])
          allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).and_return(mock_devices_response)
          allow(requested_item).to receive(:cmdb_requests).and_return(cmdb_requests_double)
          allow(cmdb_requests_double).to receive(:destroy_all)

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
          requested_item.save!

          expect(Itam::Cache::ConfigItem.fetch_data_from_cache('item_data')&.dig(:devices, device_id, :name)).to eq(mock_devices_response.first[:name])
          expect(cmdb_requests_double).to have_received(:destroy_all)
        end
      end

      context 'when itam_powered_from_device42 is disabled (legacy)' do
        before do
          allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'should change the config item state to IN_USE if requested item is delivered and IN_STOCK if returned' do
          requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1)
          config_item = create_config_item(ci_type_id: @account.ci_types.hardware.id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'), asset_state: Cmdb::CmdbHelper::IN_STOCK)
          requested_item.cmdb_requests_attributes = { item_ids: config_item.id }.transform_keys(&:to_s)
          requested_item.save!

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
          requested_item.save!
          asset_state_post_delivered = requested_item.config_items.first.asset_state
          expect(asset_state_post_delivered).to eql(Cmdb::CmdbHelper::IN_USE)

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:returned]
          requested_item.save!
          asset_state_post_returned = requested_item.config_items.first.asset_state
          expect(asset_state_post_returned).to eql(Cmdb::CmdbHelper::IN_STOCK)
        end

        it 'destroys all cmdb_requests when stage changes to cancelled' do
          requested_item = create_catalog_requested_item(@service_request.id, @loaner_item.id, 1)
          config_item = create_config_item(ci_type_id: @account.ci_types.hardware.id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'), asset_state: Cmdb::CmdbHelper::IN_STOCK)
          requested_item.cmdb_requests_attributes = { item_ids: config_item.id }.transform_keys(&:to_s)
          requested_item.save!

          expect(requested_item.cmdb_requests.count).to eq(1)

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
          requested_item.save!

          expect(requested_item.cmdb_requests.count).to eq(0)
        end
      end

      context 'guard clauses' do
        let(:requested_item) { create_catalog_requested_item(@service_request.id, @loaner_item.id, 1) }

        before do
          allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'does not execute when cmdb feature is not enabled' do
          allow(requested_item.account).to receive(:features_included?).and_call_original
          allow(requested_item.account).to receive(:features_included?).with(:cmdb).and_return(false)
          devices_writer_double = instance_double(Itam::Services::Cmdb::DevicesWriter)
          allow(Itam::Services::Cmdb::DevicesWriter).to receive(:new).and_return(devices_writer_double)

          requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
          requested_item.save!

          expect(Itam::Services::Cmdb::DevicesWriter).not_to have_received(:new)
        end
      end
    end
  end
end
