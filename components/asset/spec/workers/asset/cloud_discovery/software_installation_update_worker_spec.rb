# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Asset::CloudDiscovery::SoftwareInstallationUpdateWorker do
  include Asset::CloudDiscoverySpecHelper

  before_all do
    @azure_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:azure_vm])
  end

  it 'should log an error if exception is raised' do
    expect(Rails.logger).to receive(:error).with(/Error occurred in updating software details for cloud_asset/).at_least(:once)

    allow(Asset::CloudDiscovery::SoftwareInstallationUpdater).to receive(:call).and_raise(StandardError)
    expect { Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: 1, provider_type: 'AWS'}) }.to raise_error(StandardError)
  end

  it 'should log a message if upsert installations is not successful' do
    test_item_id = "i-#{Time.now.to_i}"
    probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: test_item_id, provider: 'AZURE' }})
    test_asset = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@azure_vm_type.parent_ci_type}" => test_item_id } })

    expect(Rails.logger).to receive(:error).with(/Error occurred in upserting software installations for cloud_asset/).at_least(:once)

    allow_any_instance_of(Cmdb::Discovery::InstalledApplicationsUpsert).to receive(:call).and_return({ success: false, error: StandardError })
    allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
    Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: test_asset.id, provider_type: 'AZURE'})
  end

  it 'should not update software installations if probe_asset_payload is not present' do
    test_item_id = "i-#{Time.now.to_i}"
    test_asset = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@azure_vm_type.parent_ci_type}" => test_item_id } })

    allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
    Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: test_asset.id, provider_type: 'AZURE'})
    expect(test_asset.reload.application_installations.count).to be_eql(0)
  end

  it 'should not set identifier_hash for cloud asset if serial number is not present probe_asset_payload' do
    test_item_id = "i-#{Time.now.to_i}"
    probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', serial_number: '', cloud_info: {instance_id: test_item_id, provider: 'AZURE' }})
    test_asset = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@azure_vm_type.parent_ci_type}" => test_item_id } })

    allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
    Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: test_asset.id, provider_type: 'AZURE'})
    expect(test_asset.reload.application_installations.count).to be > 0
    expect(test_asset.identifier_hash).to be_nil
  end

  it 'should not update software installations from s3 when item_id of azure vm asset is not present' do
    test_item_id = "i-#{Time.now.to_i}"
    probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', serial_number: '', cloud_info: {instance_id: test_item_id, provider: 'AZURE' }})
    test_asset = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: 'Cmdb::AzureDiscovery' })

    allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
    Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: test_asset.id, provider_type: 'AZURE'})
    expect(test_asset.reload.application_installations.count).to be > 0
    expect(test_asset.identifier_hash).to be_nil
  end

  it 'should not update software installations from s3 when item_id of vmware vcenter vm asset is not present' do
    test_item_id = "i-#{Time.now.to_i}"
    probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', serial_number: '', cloud_info: {instance_id: test_item_id, provider: 'VMWARE_VCENTER' }})
    test_asset = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: 'Cmdb::VmwareVcenterDiscovery' })

    allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
    Asset::CloudDiscovery::SoftwareInstallationUpdateWorker.new.perform({ cloud_asset_id: test_asset.id, provider_type: 'VMWARE_VCENTER'})
    expect(test_asset.reload.application_installations.count).to be > 0
    expect(test_asset.identifier_hash).to be_nil
  end
end
