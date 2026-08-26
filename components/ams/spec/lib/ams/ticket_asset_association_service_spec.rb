# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

RSpec.describe Ams::TicketAssetAssociationService do
  include TicketHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper


  let_it_be(:ticket) do
    create_ticket({ source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts]})
  end

  before_all do
    @account.make_current
    @account.features.service_awareness.create
    Erm::Migrate::CloudDiscoveryPhase2.execute!
  end

  describe '#call' do
    context 'when hostname is sent' do
      it 'does not attach if there are no matching assets' do
        hostname = Faker::Lorem.word
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).to be_nil
      end

      it 'does not attach if matched assets are in trash' do
        hostname = Faker::Lorem.word
        create_config_item({ name: hostname, deleted: true })
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).to be_nil
      end

      it 'attaches asset with hostname' do
        hostname = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id
        hostname_field = Cmdb::CiTypeField.find_by(name: "hostname_#{asset_type_id}")
        asset = create_config_item({ ci_type_id: asset_type_id, level_field_attributes: { hostname_field.name => hostname } })
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'attaches asset with display_name' do
        hostname = Faker::Lorem.word
        asset = create_config_item({ name: hostname })
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'attaches asset with aws vm image id instance id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'attaches asset with aws rds hosted zone id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      end

      it 'attaches asset with aws disk kms key id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_disk, 'cd_default_kms_key_id', hostname)
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'does not attach asset if there are multiple assets with same hostname' do
        hostname = Faker::Lorem.word
        2.times { create_asset_with_field(:computer, 'default_hostname', hostname) }
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).to be_nil
      end

      it 'does not attach asset if there are multiple assets with same display_name' do
        hostname = Faker::Lorem.word
        2.times { create_config_item({ name: hostname }) }
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).to be_nil
      end

      it 'does not attach asset if there are multiple assets with same aws_resource' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        create_asset_with_field(:aws_disk, 'cd_default_kms_key_id', hostname)
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_impacted_services.first
        expect(association).to be_nil
      end

      it 'attaches asset with name even if there are other assets matching with host_name and aws_resource' do
        hostname = Faker::Lorem.word
        asset = create_config_item({ name: hostname })
        create_asset_with_field(:computer, 'default_hostname', hostname)
        create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'attaches asset with display_name even if there are other assets matching with aws_resource' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        asset = create_config_item({ name: hostname })
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
      ensure
        ticket.cmdb_requests.destroy_all
      end

      it 'does not attach asset with display_name when association already exists' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        asset = create_config_item({ name: hostname })
        ticket.cmdb_requests.create!(item_id: asset.id)
        association_count = ticket.cmdb_requests.size
        described_class.call(ticket: ticket, params: { hostname: hostname })
        association = ticket.cmdb_requests.first
        expect(association).not_to be_nil
        expect(association.item_id).to eq(asset.id)
        expect(association_count).to eq(ticket.cmdb_requests.size)
      end

      it 'does not dettach asset if there are multiple assets with same hostname' do
        hostname = Faker::Lorem.word
        assets = []
        2.times { assets << create_asset_with_field(:computer, 'default_hostname', hostname) }
        ticket.cmdb_requests.build(item_id: assets[0].id).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(1)
      end

      it 'dettaches asset if there is a single asset matching the hostname' do
        hostname = Faker::Lorem.word
        assets = create_asset_with_field(:computer, 'default_hostname', hostname + "xyz")
        assets.update!(name: hostname)
        ticket.cmdb_requests.build(item_id: assets.id, added_by: Cmdb::Request::ADDED_BY[:alert_management]).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(0)
      end

      it 'dettaches asset if there is a single asset matching the vmware center hostname' do
        hostname = Faker::Lorem.word
        assets = create_asset_with_field(:vmware_vcenter_vm, 'default_hostname', hostname)
        ticket.cmdb_requests.build(item_id: assets.id, added_by: Cmdb::Request::ADDED_BY[:alert_management]).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(0)
      end

      it 'dettaches asset if there is a single asset matching the instance_id' do
        hostname = Faker::Lorem.word
        assets = create_asset_with_field(:aws_network_interface, 'default_instance_id', hostname)
        ticket.cmdb_requests.build(item_id: assets.id, added_by: Cmdb::Request::ADDED_BY[:alert_management]).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(0)
      end

      it 'does not dettaches asset if there is a single asset matching the hostname but the ticket request is not mapped to item' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:computer, 'default_hostname', hostname)
        ticket.cmdb_requests.build(item_id: nil, added_by: Cmdb::Request::ADDED_BY[:alert_management]).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(1)
      end

      it 'does not dettaches asset if there is no single asset matching the hostname' do
        hostname = Faker::Lorem.word
        assets = create_asset_with_field(:computer, 'default_hostname', hostname + "xyz")
        ticket.cmdb_requests.build(item_id: assets.id, added_by: Cmdb::Request::ADDED_BY[:alert_management]).save(validate: false)
        described_class.call(ticket: ticket, params: { hostname: hostname, detach: true })
        expect(ticket.cmdb_requests.count).to be(1)
      end
    end

    context 'when id is sent' do
      context 'when attach' do
        it 'should not detach service asset to ticket without service awareness feature' do
          asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
          ticket.cmdb_impacted_services.create!(item_id: asset.id)
          @account.features.service_awareness.destroy
          described_class.call(ticket: ticket, params: { id: asset.display_id, detach: true })
          association = ticket.cmdb_impacted_services.find_by(item_id: asset.id)
          expect(association).not_to be_nil
          expect(association.item_id).to eq(asset.id)
        ensure
          @account.features.service_awareness.create
          ticket.cmdb_impacted_services.destroy_all
        end

        context 'with single asset_id' do
          it 'should add service asset to ticket' do
            asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
            described_class.call(ticket: ticket, params: { id: asset.display_id })
            association = ticket.cmdb_impacted_services.first
            expect(association).not_to be_nil
            expect(association.item_id).to eq(asset.id)
          end

          it 'should not add non-service asset to ticket' do
            asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id })
            described_class.call(ticket: ticket, params: { id: asset.display_id })
            association = ticket.cmdb_impacted_services.first
            expect(association).to be_nil
          end

          it 'should not add deleted asset to ticket' do
            asset = create_config_item(deleted: true)
            described_class.call(ticket: ticket, params: { id: asset.display_id })
            association = ticket.cmdb_impacted_services.first
            expect(association).to be_nil
          end

          it 'should not throw error if asset is already attached' do
            asset = create_config_item
            ticket.cmdb_impacted_services.create!(item_id: asset.id)
            expect do
              described_class.call(ticket: ticket, params: { id: asset.display_id })
            end.not_to raise_error
          end
        end
      end

      context 'when detach' do
        it 'should not remove service asset from ticket without service awareness feature' do
          asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
          ticket.cmdb_impacted_services.create!(item_id: asset.id)
          @account.reload.features.service_awareness.destroy
          described_class.call(ticket: ticket, params: { id: asset.display_id, detach: true })
          association = ticket.cmdb_impacted_services.find_by(item_id: asset.id)
          expect(association).not_to be_nil
          expect(association.item_id).to eq(asset.id)
        ensure
          @account.features.service_awareness.create
          ticket.cmdb_impacted_services.destroy_all
        end

        it 'should remove service asset from ticket' do
          asset = create_config_item_list_without_call_back(1, {ci_type_id: @account.ci_types.services, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id })[0]
          ticket.cmdb_impacted_services.create!(item_id: asset.id)
          described_class.call(ticket: ticket, params: { id: asset.display_id, detach: true })
          association = ticket.cmdb_impacted_services.find_by(item_id: asset.id)
          expect(association).to be_nil
        end

        it 'should not remove non-service asset from ticket' do
          asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id })
          ticket.cmdb_impacted_services.create!(item_id: asset.id)
          described_class.call(ticket: ticket, params: { id: asset.display_id, detach: true })
          association = ticket.cmdb_impacted_services.find_by(item_id: asset.id)
          expect(association).not_to be_nil
          expect(association.item_id).to eq(asset.id)
        ensure
          ticket.cmdb_impacted_services.destroy_all
        end

        it 'should not throw error if asset is not associated to ticket' do
          asset = create_config_item
          expect do
            described_class.call(ticket: ticket, params: { id: asset.display_id, detach: true })
          end.not_to raise_error
        end
      end
    end

    context 'when both id and hostname is sent' do
      it 'attaches both assets if valid' do
        hostname = Faker::Lorem.word
        hostname_asset = create_config_item({ name: hostname })
        service_asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
        described_class.call(ticket: ticket, params: { id: service_asset.display_id, hostname: hostname })
        expect(ticket.cmdb_impacted_services.size).to eq(1)
        expect(ticket.cmdb_requests.size).to eq(1)
        expect(ticket.cmdb_impacted_services.first.item_id).to eq(service_asset.id)
        expect(ticket.cmdb_requests.first.item_id).to eq(hostname_asset.id)
      ensure
        ticket.cmdb_impacted_services.destroy_all
        ticket.cmdb_requests.destroy_all
      end
    end

    context 'when alert information is sent' do
      it 'attaches asset with alert information' do
        asset = create_config_item
        alert_info = {
          id: Faker::Number.number(digits: 8),
          subject: Faker::Lorem.word,
          hostname: Faker::Lorem.word
        }
        allow(RequestStore.store).to receive(:[]=)
        expect(RequestStore.store).to receive(:[]=).with('health_status_event_info', alert_info)
        described_class.call(ticket: ticket, params: { id: asset.display_id, alert: alert_info })
      end
    end

    context 'when itam_powered_from_device42 is enabled' do

      before do
        @account.enable_itam_powered_from_device42!
      end

      after(:each) do
        @account.clear_itam_powered_from_device42!
      end

      it 'associates the passed CI to the incident' do
        ci_id = Faker::Number.number(digits: 2)
        ci_category = Itam::Cmdb::Request::ITEM_TYPE.keys[2].to_s.singularize # device category
        described_class.call(ticket: ticket, params: { id: ci_id, ci_category: ci_category })
        actual_record = ticket.cmdb_requests.first
        expect(actual_record.item_id).to be(ci_id)
        expect(actual_record.item_type).to be(Itam::Cmdb::Request::ITEM_TYPE[:devices])
      end

      it 'with detachment action disassociates the CI from the incident' do
        ci_id = Faker::Number.number(digits: 2)
        ci_category = Itam::Cmdb::Request::ITEM_TYPE.keys[2].to_s.singularize
        # First call for attachment
        described_class.call(ticket: ticket, params: { id: ci_id, ci_category: ci_category })
        record = ticket.cmdb_requests.first
        expect(record.item_id).to be(ci_id)
        expect(record.item_type).to be(Itam::Cmdb::Request::ITEM_TYPE[:devices])
        # Second call for detachment
        described_class.call(ticket: ticket, params: { id: ci_id, ci_category: ci_category, detach: true })
        updated_record = ticket.reload.cmdb_requests.first
        expect(updated_record).to be(nil)
      end

      it 'no disassociation occurs during detachment if the CI is not linked to the incident' do
        ci_id = Faker::Number.number(digits: 2)
        ci_category = Itam::Cmdb::Request::ITEM_TYPE.keys[2].to_s.singularize
        described_class.call(ticket: ticket, params: { id: ci_id, ci_category: ci_category, detach: true })
        updated_record = ticket.reload.cmdb_requests.first
        expect(updated_record).to be(nil)
      end
    end
  end

  private

  def create_asset_with_field(asset_type, field, value)
    asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[asset_type]).id
    if field.eql?('default_hostname')
      asset_type_field = Cmdb::CiTypeField.find_by(name: "hostname_#{asset_type_id}")
    elsif field.include?('cd_default_')
      split_field = field.split('cd_default_')
      name_value = "#{split_field[1]}_#{asset_type_id}"
      asset_type_field = Cmdb::CiTypeField.find_by(name: name_value)
    else
      asset_type_field = Cmdb::CiTypeField.find_by(field_type: field, ci_type_id: asset_type_id)
    end
    # asset_type_field = field.eql?('default_hostname') ? Cmdb::CiTypeField.find_by(name: "hostname_#{asset_type_id}") : Cmdb::CiTypeField.find_by(field_type: field)
    create_config_item({ ci_type_id: asset_type_id, level_field_attributes: { asset_type_field.name => value }})
  end
end
