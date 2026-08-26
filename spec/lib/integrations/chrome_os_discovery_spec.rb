# frozen_string_literal: false
require 'spec_helper'
require_relative '../../../components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb'
require_relative '../../../components/cmdb/spec/helpers/cmdb/product_helper.rb'

describe Integrations::ChromeOsDiscovery, type: :service do

  include ChromeOsDiscoveryHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  before_all do
    @google_account = Integrations::GoogleAccount.create(name: 'sjbceoubc', account_id: Account.current.id)
    @laptop_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id
    @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id
    @computer_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]].id
    @disk_space_hash = [{
      "volumeInfo": [
        {"volumeId": "/home/chronos/u-fec8f5cd245929dc4493af32e2ccd64f59f75994/ShareCache",
          "storageTotal": "116810829824",
          "storageFree": "104721035264"
        },
        {"volumeId": "/media/archive",
          "storageTotal": "4104798208",
          "storageFree": "4104798208"
        },
        {"volumeId": "/media/fuse/drivefs-03b351ceef8fcc2ff6f2bbedcda30a03",
          "storageTotal": "1152921504606846976",
          "storageFree": "1152921504547889152"
        }
      ]
    }]
  end

  it 'should update user while updating asset' do
    level_field_attributes = {"serial_number_#{@hardware_ci_type}" => 'SERIAL001'}
    asset = create_config_item(ci_type_id: @laptop_ci_type_id, level_field_attributes: level_field_attributes)
    add_new_user(account, {email: 'saranya@yopmail.com'})
    chrome_device_hash = { 'chromeosdevices' => [chrome_discovery_payload({ serial_number: 'SERIAL001', name: asset.name, annotatedUser: 'saranya@yopmail.com' })] }
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset.reload
    expect(asset.user&.email).to eql(chrome_device_hash['chromeosdevices'][0]['annotatedUser'])
  end

  it 'should update asset state while updating asset' do
    level_field_attributes = {"serial_number_#{@hardware_ci_type}" => 'SERIAL001'}
    asset = create_config_item({ ci_type_id: @laptop_ci_type_id, level_field_attributes: level_field_attributes })
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({serial_number: 'SERIAL001', status: 'DEPROVISIONED' })]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    expect(asset.reload.state_name).to eql('Retired')
  end

  it 'should assign status as In Use while creating a new asset' do
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({ serial_number:'FW-KJSHGFYI1233', status: '' })]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: 'FW-KJSHGFYI1233')
    expect(asset.reload.state_name).to eql('In Use')
  end

  it 'should map the right asset state while creating a new asset' do
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({ serial_number:'FWS-KAJDYIO256', status:'DEPROVISIONED'})]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: 'FWS-KAJDYIO256')
    expect(asset.state_name).to eql('Retired')
  end

  it 'should create asset with source mapping' do
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({ serial_number:'FWS-KAJDYIO256', status:'DEPROVISIONED'})]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: 'FWS-KAJDYIO256')
    expect(asset&.author_type).to eql(Cmdb::CmdbHelper::CHROME_CONNECTOR_AUTHOR)
    expect(asset.sources.pluck(:name)).to eql(['Chrome Connector'])
  end

  it 'should log error when source is not present' do
    chrome_source = Cmdb::ConfigItemSource.find_by(value: 'Chrome Connector')
    chrome_source.update(value: 'Chrome Connector1')
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({ serial_number:'FWS-KAJDYIO256', status:'DEPROVISIONED'})]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: 'FWS-KAJDYIO256')
    expect(asset).to be_nil
  ensure
    chrome_source.update(value: 'Chrome Connector')
  end

  it 'should set disk space while creating a new asset' do
    serial_number = "ASSET-#{DateTime.now}"
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({ serial_number: serial_number, disk_space: @disk_space_hash})]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: serial_number)
    expect(asset.reload.send("disk_space_#{@computer_ci_type_id}")).to be(113)
  end

  it 'should update disk space' do
    serial_number = "ASSET-#{DateTime.now}"
    level_field_attributes = {"serial_number_#{@hardware_ci_type_id}" => serial_number, "disk_space_#{@computer_ci_type_id}" => 15}
    create_config_item({ ci_type_id: @computer_ci_type_id, level_field_attributes: level_field_attributes })
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({serial_number: serial_number, disk_space: @disk_space_hash })]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: serial_number)
    expect(asset.send("disk_space_#{@computer_ci_type_id}")).to be(113)
  end

  it 'should not update disk space when invalid volumeInfo is present' do
    serial_number = "ASSET-#{DateTime.now}"
    level_field_attributes = {"serial_number_#{@hardware_ci_type_id}" => serial_number}
    create_config_item({ ci_type_id: @computer_ci_type_id, level_field_attributes: level_field_attributes })
    disk_space_hash = [{
      "volumeInfo": [
        {"volumeId": "/media/fuse/fusebox",
          "storageTotal": "4104798208",
          "storageFree": "4104798208"
        },
        {"volumeId": "/media/fuse/drivefs-03b351ceef8fcc2ff6f2bbedcda30a03",
          "storageTotal": "1152921504606846976",
          "storageFree": "1152921504547889152"
        }
      ]
    }]
    chrome_device_hash = {'chromeosdevices' => [chrome_discovery_payload({serial_number: serial_number, disk_space: disk_space_hash })]}
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    asset = Cmdb::ConfigItem.find_by(name: serial_number)
    expect(asset.send("disk_space_#{@computer_ci_type_id}")).to be(0)
  end

  it 'should update last audit time of the asset using the last sync attribute' do
    Account.current.enable_itam_rate_limit!
    chrome_sync_time = (Time.zone.now - 1.day).to_s
    asset = create_config_item({ ci_type_id: @laptop_ci_type_id, level_field_attributes: {"serial_number_#{@hardware_ci_type}" => 'SERIAL0011'} })
    chrome_device_hash = { 'chromeosdevices' => [chrome_discovery_payload({ serial_number: 'SERIAL0011', last_sync: chrome_sync_time })] }
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    expect(asset.reload.level_fields_hash["last_audit_date_#{@hardware_ci_type}"].to_s).to eql(chrome_sync_time)
  ensure
    Account.current.clear_itam_rate_limit!
  end

  it 'should not use lastSync property for last audit if rate limit flag is disabled' do
    Account.current.clear_itam_rate_limit!
    chrome_sync_time = (Time.zone.now - 1.day).to_s
    asset = create_config_item({ ci_type_id: @laptop_ci_type_id, level_field_attributes: {"serial_number_#{@hardware_ci_type}" => 'SERIAL0011'} })
    chrome_device_hash = { 'chromeosdevices' => [chrome_discovery_payload({ serial_number: 'SERIAL0011', last_sync: chrome_sync_time })] }
    sidekiq_inline do
      Integrations::ChromeOsDiscovery.new(@google_account).send(:process_response, chrome_device_hash)
    end
    expect(asset.reload.level_fields_hash["last_audit_date_#{@hardware_ci_type}"].to_s).not_to eql(chrome_sync_time)
  end
end
