# frozen_string_literal: true
RSpec.shared_examples 'ItamPlaceholdersDrop' do |module_name:|
  include ItamSpecHelper

  before(:each) do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
  end

  let(:module_drop) { "#{module_name}/#{module_name}_drop".camelize }
  let(:record) { send(:"create_#{module_name}") }

  it 'should return associated_inventory_asset ids and names' do
    record.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
    allow_any_instance_of(Itam::Services::Cmdb::AssetsReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_assets({ 1 => 'asset1', 2 => 'asset2'}))

    drop = module_drop.constantize.new(record)

    expect(drop.associated_inventory_asset_ids).to eq('1, 2')
    expect(drop.associated_inventory_asset_names).to eq('asset1, asset2')
  end

  it 'should return associated_inventory_device ids and names' do
    record.update({'device42_cmdb_requests_attributes' => {'device_ids' => [1, 2] }})
    allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_devices({ 1 => 'device1', 2 => 'device2'}))

    drop = module_drop.constantize.new(record)

    expect(drop.associated_inventory_device_ids).to eq('1, 2')
    expect(drop.associated_inventory_device_names).to eq('device1, device2')
  end

  it 'should return associated_inventory_resource ids and names' do
    record.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
    allow_any_instance_of(Itam::Services::Cmdb::ResourcesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_resources({ 1 => 'resource1', 2 => 'resource2'}))

    drop = module_drop.constantize.new(record)

    expect(drop.associated_inventory_resource_ids).to eq('1, 2')
    expect(drop.associated_inventory_resource_names).to eq('resource1, resource2')
  end

  it 'should return associated_business_service ids and names' do
    record.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2] }})
    allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({ 1 => 'bs1', 2 => 'bs2'}))

    drop = module_drop.constantize.new(record)

    expect(drop.associated_business_service_ids).to eq('1, 2')
    expect(drop.associated_business_service_names).to eq('bs1, bs2')
  end

  if(module_name.eql?('change'))
    it 'should return impacted_business_service ids and names' do
    record.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser] }})
    allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({ 1 => 'bs1', 2 => 'bs2'}))

    drop = module_drop.constantize.new(record)

    expect(drop.impacted_business_service_ids).to eq('1, 2')
    expect(drop.impacted_business_service_names).to eq('bs1, bs2')
  end
  end

end
