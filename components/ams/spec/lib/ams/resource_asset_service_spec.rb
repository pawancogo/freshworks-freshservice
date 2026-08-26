# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ams::ResourceAssetService, type: :helper do
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper

  before_all do
    @account.make_current
    @account.features.service_awareness.create
    Erm::Migrate::CloudDiscoveryPhase2.execute!
  end

  describe '#call' do
    context 'when hostname is sent' do
      it 'does not attach if there are no matching assets' do
        hostname = Faker::Lorem.word
        result = described_class.call( resource: hostname )
        expect(result).to be_nil
      end

      it 'does not attach if matched assets are in trash' do
        hostname = Faker::Lorem.word
        create_config_item({ name: hostname, deleted: true })
        result = described_class.call( resource: hostname )
        expect(result).to be_nil
      end

      it 'attaches asset with hostname' do
        hostname = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id
        hostname_field = Cmdb::CiTypeField.find_by(name: "hostname_#{asset_type_id}")
        asset = create_config_item({ ci_type_id: asset_type_id, level_field_attributes: { hostname_field.name => hostname } })
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'attaches asset with display_name' do
        hostname = Faker::Lorem.word
        asset = create_config_item({ name: hostname })
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'attaches asset with aws vm image id instance id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'attaches asset with aws rds hosted zone id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'attaches asset with aws disk kms key id' do
        hostname = Faker::Lorem.word
        asset = create_asset_with_field(:aws_disk, 'cd_default_kms_key_id', hostname)
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'does not attach asset if there are multiple assets with same hostname' do
        hostname = Faker::Lorem.word
        2.times { create_asset_with_field(:computer, 'default_hostname', hostname) }
        result = described_class.call( resource: hostname )
        expect(result).to be_nil
      end

      it 'does not attach asset if there are multiple assets with same display_name' do
        hostname = Faker::Lorem.word
        2.times { create_config_item({ name: hostname }) }
        result = described_class.call( resource: hostname )
        expect(result).to be_nil
      end

      it 'does not attach asset if there are multiple assets with same aws_resource' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        create_asset_with_field(:aws_disk, 'cd_default_kms_key_id', hostname)
        result = described_class.call( resource: hostname )
        expect(result).to be_nil
      end

      it 'attaches asset with name even if there are other assets matching with host_name and aws_resource' do
        hostname = Faker::Lorem.word
        asset = create_config_item({ name: hostname })
        create_asset_with_field(:computer, 'default_hostname', hostname)
        create_asset_with_field(:aws_vm, 'cd_default_image_id', hostname)
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'attaches asset with display_name even if there are other assets matching with aws_resource' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        asset = create_config_item({ name: hostname })
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
      end

      it 'does not attach asset with display_name when association already exists' do
        hostname = Faker::Lorem.word
        create_asset_with_field(:aws_rds, 'cd_default_hosted_zone_id', hostname)
        asset = create_config_item({ name: hostname })
        result = described_class.call( resource: hostname )
        expect(result).not_to be_nil
        expect(result.id).to eq(asset.id)
        expect(result.display_id).to eq(asset.display_id)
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
    create_config_item({ ci_type_id: asset_type_id, level_field_attributes: { asset_type_field.name => value } })
  end
end
