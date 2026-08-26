# frozen_string_literal: true
module ItamSpecHelper
  include Itil::BusinessObject::BoConstants
  include Itam::Constants

  private

  (Itam::Constants::CI_CATEGORIES + Itam::Constants::ITAM_FIELD_TYPES_WITH_CUSTOM_OPTIONS).each do |reader_type|

    define_method "filter_and_pluck_response_of_#{reader_type.pluralize}" do |id_name_hash|
      records = []
      id_key, name_key = "Itam::Services::Cmdb::#{reader_type.pluralize.camelize}Reader".constantize::KEY_NAMES[:id], "Itam::Services::Cmdb::#{reader_type.pluralize.camelize}Reader".constantize::KEY_NAMES[:name]
      id_name_hash.each do |id, name|
        records << { id_key => id, name_key => name }
      end
      records
    end

  end

  def stub_reader_response(reader_class, stubbed_response)
    allow_any_instance_of(reader_class.constantize).to receive(:filter).with(anything).and_return(stubbed_response)
  end

  def stubbed_inventory_assets_reader_response(args = {})
    {
    "assets": [
        {
            "type": args[:type] || 'Monitor',
            "type_id": args[:type_id] || 4,
            "impact": args[:impact] || 'low',
            "name": args[:name] || 'test asset 1',
            "asset_id": args[:asset_id] || 1,
            "department_id": args[:department_id],
            "user_id": args[:user_id],
            "group_id": args[:group_id],
            "agent_id": args[:agent_id]
        }
    ],
    "meta": {
        "per_page": 1,
        "page": 1,
        "total_count": 1
    }
}.deep_stringify_keys!
  end

  def stubbed_inventory_devices_reader_response(args = {})
    {
    "meta": {
        "per_page": 100,
        "page": 1,
        "total_count": 1
    },
    "devices": [
        {
            "type": args[:type] || 'Physical',
            "type_id": args[:type_id] || 2,
            "impact": args[:impact] || 'low',
            "physicalsubtype_id": args[:physicalsubtype_id] || 14,
            "name": args[:name] || 'test device 1',
            "user_id": args[:user_id],
            "group_id": args[:group_id],
            "agent_id": args[:agent_id],
            "virtualsubtype_id": args[:virtualsubtype_id],
            "department_id": args[:department_id],
            "physicalsubtype": args[:physicalsubtype] || 'Laptop',
            "device_id": args[:device_id] || 1,
            "virtualsubtype": args[:virtualsubtype]
        }
    ]
}.deep_stringify_keys!
  end

  def stubbed_inventory_resources_reader_response(args = {})
    {
    "resource": [
        {
            "impact": args[:impact] || 'low',
            "user_id": args[:user_id],
            "group_id": args[:group_id],
            "agent_id": args[:agent_id],
            "department_id": args[:department_id],
            "id": args[:resource_id] || 1,
            "resource_name": args[:name] || 'test resource 1',
        }
    ],
    "meta": {
        "total_count": 1,
        "per_page": 1,
        "page": 1
    }
}.deep_stringify_keys!
  end

  def expected_assets_reader_result(args = {})
    {'asset_type_id_value' => args[:asset_type_id_value] || 'Monitor',
   'asset_type_id' => args[:asset_type_id] || 4,
   'impact' => args[:impact] || 'low',
   'name' => args[:name] || 'test asset 1',
   'id' => args[:id] || 1,
   'department_id' =>  args[:department_id],
   'user_id' => args[:user_id],
   'group_id' => args[:group_id],
   'agent_id' => args[:agent_id],
    }.merge(additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id)))
  end

  def expected_devices_reader_result(args = {})
    {'device_type_id_value' => Itam::Constants::DEVICE_TYPES_VALUE_BY_ID[args[:device_type_id]] || 'Physical',
   'device_type_id' => args[:device_type_id] || 2,
   'impact' => args[:impact] || 'low',
   'physicalsubtype_id' => args[:physicalsubtype_id] || 14,
   'name' => args[:name] || 'test device 1',
   'department_id' => args[:department_id],
   'user_id' => args[:user_id],
   'group_id' => args[:group_id],
   'virtualsubtype_id' => args[:virtualsubtype_id],
   'agent_id' => args[:agent_id],
   'physicalsubtype_id_value' => args[:physicalsubtype] || 'Laptop',
   'id' => args[:id] || 1,
   'virtualsubtype_id_value' => args[:virtualsubtype]
   }.merge(additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id)))
  end

  def expected_resources_reader_result(args = {})
    {
 'impact' => args[:impact] || 'low',
 'name' => args[:name] || 'test resource 1',
 'id' => args[:id] || 1,
 'department_id' => args[:department_id],
 'user_id' => args[:user_id],
 'group_id' => args[:group_id],
 'agent_id' => args[:agent_id],
}.merge(additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id)))
  end

  def additional_placeholder_attributes(args)
    additional_attributes = {}
    user_by = User.find_by(id: args[:user_id])
    managed_by = User.find_by(id: args[:agent_id])

    additional_attributes['department_id_value'] = Itil::Department.find_by(id: args[:department_id])&.name
    additional_attributes['user_id_value'] = user_by&.deactivated_name
    additional_attributes['used_by_email'] = user_by&.email
    additional_attributes['agent_id_value'] = managed_by&.deactivated_name
    additional_attributes['managed_by_email'] = managed_by&.email
    additional_attributes['group_id_value'] = Group.find_by(id: args[:group_id])&.name
    additional_attributes
  end

  def stubbed_asset_fields_from_itam
    {'asset_fields': [
{
    "label": 'Asset Name',
    "name": 'asset_name',
    "field_name": 'asset_name',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.name',
    "placeholder_path": 'payload.model_properties.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Service Level',
    "name": 'service_level',
    "field_name": 'service_level',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": '/api/_/itam/assetservicelevel/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.service_level.id',
    "placeholder_path": 'payload.model_properties.service_level.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Customer Name',
    "name": 'customer_name',
    "field_name": 'customer_name',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": '/api/_/itam/customer/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.customer.id',
    "placeholder_path": 'payload.model_properties.customer.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Building Name',
    "name": 'building_name',
    "field_name": 'building_name',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": '/api/_/itam/building/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.location.building.id',
    "placeholder_path": 'payload.model_properties.location.building.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Storage Room Name',
    "name": 'storage_room_name',
    "field_name": 'storage_room_name',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": '/api/_/itam/storageroom/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.location.storage_room.id',
    "placeholder_path": 'payload.model_properties.location.storage_room.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Asset Type',
    "name": 'asset_type',
    "field_name": 'asset_type',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.asset_type.id',
    "placeholder_path": 'payload.model_properties.asset_type.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Vendor Name',
    "name": 'vendor_name',
    "field_name": 'vendor_name',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": '/api/_/itam/vendor/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.vendor.id',
    "placeholder_path": 'payload.model_properties.vendor.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Module Host',
    "name": 'module_host',
    "field_name": 'module_host',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.module_host.id',
    "placeholder_path": 'payload.model_properties.module_host.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Module Slot',
    "name": 'module_slot',
    "field_name": 'module_slot',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.module_slot',
    "placeholder_path": 'payload.model_properties.module_slot',
    "workspace_id": 'tbd'
},
{
    "label": 'Rack Name',
    "name": 'rack_name',
    "field_name": 'rack_name',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": '/api/_/itam/rack/autocomplete',
    "choices": nil,
    "payload_path": 'payload.model_properties.location.rack.id',
    "placeholder_path": 'payload.model_properties.location.rack.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Start at',
    "name": 'numbering_start_from',
    "field_name": 'numbering_start_from',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.numbering_start_from',
    "placeholder_path": 'payload.model_properties.numbering_start_from',
    "workspace_id": 'tbd'
},
{
    "label": 'Size',
    "name": 'size',
    "field_name": 'size',
    "data_type": 'integer',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.location.rack.size',
    "placeholder_path": 'payload.model_properties.location.rack.size',
    "workspace_id": 'tbd'
},
{
    "label": 'Depth',
    "name": 'depth',
    "field_name": 'depth',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": [
        {
            "id": 1,
            "value": 'Full Depth'
        },
        {
            "id": 2,
            "value": 'Half Depth'
        }
    ],
    "payload_path": 'payload.model_properties.location.rack.depth.id',
    "placeholder_path": 'payload.model_properties.location.rack.depth.name',
    "workspace_id": 'tbd'
},
{
    "label": 'Last Changed',
    "name": 'last_changed',
    "field_name": 'last_changed',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": false,
    "data_url": nil,
    "choices": nil,
    "payload_path": 'payload.model_properties.last_changed',
    "placeholder_path": 'payload.model_properties.last_changed',
    "workspace_id": 'tbd'
},
{
    "label": 'Location',
    "name": 'location_id',
    "field_name": 'location_id',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": [],
    "payload_path": 'payload.model_properties.location',
    "placeholder_path": 'payload.model_properties.location',
    "workspace_id": 'tbd'
},
{
    "label": 'Used By',
    "name": 'user_id',
    "field_name": 'user_id',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": [],
    "payload_path": 'payload.model_properties.used_by',
    "placeholder_path": 'payload.model_properties.used_by',
    "workspace_id": 'tbd'
},
{
    "label": 'Managed By',
    "name": 'agent_id',
    "field_name": 'agent_id',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": [],
    "payload_path": 'payload.model_properties.managed_by_user',
    "placeholder_path": 'payload.model_properties.managed_by_user',
    "workspace_id": 'tbd'
},
{
    "label": 'Managed By Group',
    "name": 'group_id',
    "field_name": 'group_id',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": [],
    "payload_path": 'payload.model_properties.managed_by_group',
    "placeholder_path": 'payload.model_properties.managed_by_group',
    "workspace_id": 'tbd'
},
{
    "label": 'Department',
    "name": 'department_id',
    "field_name": 'department_id',
    "data_type": 'string',
    "field_evaluator_type": 'StringField',
    "is_editable": true,
    "data_url": nil,
    "choices": [],
    "payload_path": 'payload.model_properties.department',
    "placeholder_path": 'payload.model_properties.department',
    "workspace_id": 'tbd'
}
    ] }.deep_stringify_keys
  end

  def stubbed_device_fields_from_itam
    { "device_fields": [
        {
            "label": 'Device Name',
            "name": 'device_name',
            "field_name": 'device_name',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.name',
            "placeholder_path": 'payload.model_properties.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Device Type',
            "name": 'device_type',
            "field_name": 'device_type',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": [
                {
                    "value": 'Unknown',
                    "id": 1
                },
                {
                    "value": 'Physical',
                    "id": 2
                },
                {
                    "value": 'Virtual',
                    "id": 3
                },
                {
                    "value": 'Cluster',
                    "id": 4
                }
            ],
            "payload_path": 'payload.model_properties.device_type.id',
            "placeholder_path": 'payload.model_properties.device_type.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'In Service',
            "name": 'in_service',
            "field_name": 'in_service',
            "data_type": 'boolean',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.in_service',
            "placeholder_path": 'payload.model_properties.in_service',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Service Level',
            "name": 'service_level',
            "field_name": 'service_level',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": '/api/_/itam/servicelevel/autocomplete',
            "choices": nil,
            "payload_path": 'payload.model_properties.service_level.id',
            "placeholder_path": 'payload.model_properties.service_level.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Virtual Subtype',
            "name": 'virtual_subtype',
            "field_name": 'virtual_subtype',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": [
                {
                    "id": 1,
                    "value": 'Internal VM'
                },
                {
                    "id": 2,
                    "value": 'Amazon EC2 Instance'
                },
                {
                    "id": 3,
                    "value": 'Azure Cloud Service'
                },
                {
                    "id": 4,
                    "value": 'Azure SQL Server'
                },
                {
                    "id": 5,
                    "value": 'Azure Storage'
                },
                {
                    "id": 6,
                    "value": 'Other'
                },
                {
                    "id": 7,
                    "value": 'Outscale Instance'
                },
                {
                    "id": 8,
                    "value": 'Linode Instance'
                },
                {
                    "id": 9,
                    "value": 'DigitalOcean Instance'
                },
                {
                    "id": 10,
                    "value": 'Azure Virtual Machine'
                },
                {
                    "id": 11,
                    "value": 'VMWare'
                },
                {
                    "id": 12,
                    "value": 'Citrix/Xen'
                },
                {
                    "id": 13,
                    "value": 'KVM'
                },
                {
                    "id": 14,
                    "value": 'Hyper-V'
                },
                {
                    "id": 15,
                    "value": 'Docker Container'
                },
                {
                    "id": 16,
                    "value": 'LXC Container'
                },
                {
                    "id": 17,
                    "value": 'Rackspace VM'
                },
                {
                    "id": 18,
                    "value": 'Softlayer VM'
                },
                {
                    "id": 19,
                    "value": 'QEMU'
                },
                {
                    "id": 20,
                    "value": 'Joyent Instance'
                },
                {
                    "id": 21,
                    "value": 'VirtualBox'
                },
                {
                    "id": 22,
                    "value": 'Oracle VM'
                },
                {
                    "id": 23,
                    "value": 'OpenStack'
                },
                {
                    "id": 24,
                    "value": 'Xen'
                },
                {
                    "id": 25,
                    "value": 'LPAR'
                },
                {
                    "id": 26,
                    "value": 'GCE'
                },
                {
                    "id": 27,
                    "value": 'Amazon Service'
                },
                {
                    "id": 28,
                    "value": 'Context'
                },
                {
                    "id": 29,
                    "value": 'Alibaba Cloud Instance'
                },
                {
                    "id": 30,
                    "value": 'Oracle Cloud Instance'
                },
                {
                    "id": 31,
                    "value": 'Kubernetes Container'
                },
                {
                    "id": 32,
                    "value": 'AIX VIOS'
                },
                {
                    "id": 33,
                    "value": 'Nutanix AHV'
                }
            ],
            "payload_path": 'payload.model_properties.virtual_subtype.id',
            "placeholder_path": 'payload.model_properties.virtual_subtype.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Physical Subtype',
            "name": 'physical_subtype',
            "field_name": 'physical_subtype',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": '/api/_/itam/physicalsubtype/autocomplete',
            "choices": nil,
            "payload_path": 'payload.model_properties.physical_subtype.id',
            "placeholder_path": 'payload.model_properties.physical_subtype.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Device Alias',
            "name": 'device_alias',
            "field_name": 'device_alias',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": '/api/_/itam/devicealias/autocomplete',
            "choices": nil,
            "payload_path": 'payload.model_properties.device_alias.id',
            "placeholder_path": 'payload.model_properties.device_alias.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Created At',
            "name": 'first_added',
            "field_name": 'first_added',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.first_added',
            "placeholder_path": 'payload.model_properties.first_added',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Last Edited',
            "name": 'last_edited',
            "field_name": 'last_edited',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.last_edited',
            "placeholder_path": 'payload.model_properties.last_edited',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Last Changed',
            "name": 'last_changed',
            "field_name": 'last_changed',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.last_changed',
            "placeholder_path": 'payload.model_properties.last_changed',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Ram Size Type',
            "name": 'memory_size_unit',
            "field_name": 'memory_size_unit',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": [
                {
                    "id": 1,
                    "value": 'MB'
                },
                {
                    "id": 2,
                    "value": 'GB'
                },
                {
                    "id": 3,
                    "value": 'TB'
                }
            ],
            "payload_path": 'payload.model_properties.system_resources.memory_size_unit.id',
            "placeholder_path": 'payload.model_properties.system_resources.memory_size_unit.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Hard Disk Count',
            "name": 'disk_count',
            "field_name": 'disk_count',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.system_resources.disk_count',
            "placeholder_path": 'payload.model_properties.system_resources.disk_count',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Hard Disk Size',
            "name": 'disk_size',
            "field_name": 'disk_size',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.system_resources.disk_size',
            "placeholder_path": 'payload.model_properties.system_resources.disk_size',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Hard Disk Size Type',
            "name": 'disk_size_unit',
            "field_name": 'disk_size_unit',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": [
                {
                    "id": 1,
                    "value": 'GB'
                },
                {
                    "id": 2,
                    "value": 'TB'
                },
                {
                    "id": 3,
                    "value": 'PB'
                }
            ],
            "payload_path": 'payload.model_properties.system_resources.disk_size_unit.id',
            "placeholder_path": 'payload.model_properties.system_resources.disk_size_unit.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Raid Type',
            "name": 'raid_type',
            "field_name": 'raid_type',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": [
                {
                    "id": 1,
                    "value": 'Raid 0'
                },
                {
                    "id": 2,
                    "value": 'Raid 1'
                },
                {
                    "id": 3,
                    "value": 'Raid 3'
                },
                {
                    "id": 4,
                    "value": 'Raid 5'
                },
                {
                    "id": 5,
                    "value": 'Raid 6'
                },
                {
                    "id": 6,
                    "value": 'Raid 10'
                },
                {
                    "id": 7,
                    "value": 'Raid 50'
                },
                {
                    "id": 8,
                    "value": 'Raidz'
                },
                {
                    "id": 9,
                    "value": 'Raidz2'
                }
            ],
            "payload_path": 'payload.model_properties.system_resources.raid_type.id',
            "placeholder_path": 'payload.model_properties.system_resources.raid_type.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Bios Version',
            "name": 'bios_version',
            "field_name": 'bios_version',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.bios.version',
            "placeholder_path": 'payload.model_properties.bios.version',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Bios Release Date',
            "name": 'bios_release_date',
            "field_name": 'bios_release_date',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.bios.release_date',
            "placeholder_path": 'payload.model_properties.bios.release_date',
            "workspace_id": 'tbd'
        },
        {
            "label": 'OS Version',
            "name": 'os_version',
            "field_name": 'os_version',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.os.version',
            "placeholder_path": 'payload.model_properties.os.version',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Status',
            "name": 'status',
            "field_name": 'status',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [
                {
                    "id": 1,
                    "value": 'Running'
                },
                {
                    "id": 2,
                    "value": 'Stopped'
                },
                {
                    "id": 3,
                    "value": 'Deleted'
                }
            ],
            "payload_path": 'payload.model_properties.cloud.status.id',
            "placeholder_path": 'payload.model_properties.cloud.status.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Region',
            "name": 'region',
            "field_name": 'region',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.cloud.region',
            "placeholder_path": 'payload.model_properties.cloud.region',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Location',
            "name": 'location_id',
            "field_name": 'location_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.location',
            "placeholder_path": 'payload.model_properties.location',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Managed By',
            "name": 'agent_id',
            "field_name": 'agent_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.managed_by_user',
            "placeholder_path": 'payload.model_properties.managed_by_user',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Used By',
            "name": 'user_id',
            "field_name": 'user_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": '/search/autocomplete/requesters',
            "choices": nil,
            "payload_path": 'payload.model_properties.used_by',
            "placeholder_path": 'payload.model_properties.used_by',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Managed By Group',
            "name": 'group_id',
            "field_name": 'group_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.managed_by_group',
            "placeholder_path": 'payload.model_properties.managed_by_group',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Department',
            "name": 'department_id',
            "field_name": 'department_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.department',
            "placeholder_path": 'payload.model_properties.department',
            "workspace_id": 'tbd'
        }
    ]}.deep_stringify_keys
  end

  def stubbed_resource_fields_from_itam
    {"resource_fields": [
        {
            "label": 'Resource Name',
            "name": 'resource_name',
            "field_name": 'resource_name',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.name',
            "placeholder_path": 'payload.model_properties.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Vendor Resource Subtype',
            "name": 'vendor_resource_subtype',
            "field_name": 'vendor_resource_subtype',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.vendor_resource_subtype',
            "placeholder_path": 'payload.model_properties.vendor_resource_subtype',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Vendor Resource Type',
            "name": 'vendor_resource_type',
            "field_name": 'vendor_resource_type',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.vendor_resource_type',
            "placeholder_path": 'payload.model_properties.vendor_resource_type',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Zone',
            "name": 'zone',
            "field_name": 'zone',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.zones',
            "placeholder_path": 'payload.model_properties.zones',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Region',
            "name": 'region',
            "field_name": 'region',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.region',
            "placeholder_path": 'payload.model_properties.region',
            "workspace_id": 'tbd'
        },
        {
            "label": 'In Service',
            "name": 'in_service',
            "field_name": 'in_service',
            "data_type": 'boolean',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.in_service',
            "placeholder_path": 'payload.model_properties.in_service',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Service Level',
            "name": 'service_level',
            "field_name": 'service_level',
            "data_type": 'integer',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.service_level.id',
            "placeholder_path": 'payload.model_properties.service_level.name',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Created At',
            "name": 'first_added',
            "field_name": 'first_added',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.first_added',
            "placeholder_path": 'payload.model_properties.first_added',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Last Changed',
            "name": 'last_changed',
            "field_name": 'last_changed',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.last_changed',
            "placeholder_path": 'payload.model_properties.last_changed',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Last Updated',
            "name": 'last_edited',
            "field_name": 'last_edited',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": false,
            "data_url": nil,
            "choices": nil,
            "payload_path": 'payload.model_properties.last_edited',
            "placeholder_path": 'payload.model_properties.last_edited',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Location',
            "name": 'location_id',
            "field_name": 'location_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.location',
            "placeholder_path": 'payload.model_properties.location',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Managed By',
            "name": 'agent_id',
            "field_name": 'agent_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.managed_by_user',
            "placeholder_path": 'payload.model_properties.managed_by_user',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Used By',
            "name": 'user_id',
            "field_name": 'user_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.used_by',
            "placeholder_path": 'payload.model_properties.used_by',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Department',
            "name": 'department_id',
            "field_name": 'department_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.department',
            "placeholder_path": 'payload.model_properties.department',
            "workspace_id": 'tbd'
        },
        {
            "label": 'Managed By Group',
            "name": 'group_id',
            "field_name": 'group_id',
            "data_type": 'string',
            "field_evaluator_type": 'StringField',
            "is_editable": true,
            "data_url": nil,
            "choices": [],
            "payload_path": 'payload.model_properties.managed_by_group',
            "placeholder_path": 'payload.model_properties.managed_by_group',
            "workspace_id": 'tbd'
        }
    ]}.deep_stringify_keys
  end

  def stub_fields_response(ci_category, fields)
    # allow_any_instance_of(Itam::Utils::ApiClientService).to receive(:get).and_call_original
    allow_any_instance_of(Itam::Utils::ApiClientService).to receive(:get).with({entity: ci_category.to_s}, "/api/channel/itam/ws/#{Workspace.current.display_id}/fields-config/").and_return(fields)
  end

  def assert_reader_fields(expected_result, actual_result)
    expected_result = expected_result.map(&:with_indifferent_access)
    actual_result = actual_result.map(&:with_indifferent_access)
    expected_result.each do |expected_field|
      actual_field = find_field_by_id(actual_result, expected_field)
      expect(actual_field).not_to be_nil
      if actual_field[:choices].present?
        expect(actual_field.delete(:choices)).to match(expected_field.delete(:choices))
        expect(actual_field[:choices]).to be_eql(expected_field[:choices])
      else
        expect(actual_field).to match(expected_field)
      end
    end
  end

  def find_field_by_id(actual_result, expected_field)
    actual_result.find { |f| f[:id] == expected_field[:id] }
  end

  def expected_asset_reader_fields
    [
        {id: :id, label: 'Asset ID', name: 'id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:id]),
        {id: :name, label: 'Asset Name', name: 'name', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:asset_name]),
        {id: :asset_type_id, label: 'Asset Type', name: 'asset_type_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:asset_type]),
        {id: :user_id, label: 'Used By', name: 'user_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:user_id]),
        {id: :agent_id, label: 'Managed By', name: 'agent_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:agent_id]),
        {id: :group_id, label: 'Managed By Group', name: 'group_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:group_id]),
        {id: :department_id, label: 'Department', name: 'department_id', choices: [] }.merge(INVENTORY_DEFAULT_FIELDS[:department_id]),
        {id: :impact, label: 'Impact', name: 'impact', choices: IMPACT_FIELD_CHOICES}.merge(INVENTORY_DEFAULT_FIELDS[:impact])
    ]
  end

  def expected_device_reader_fields
    [
        {id: :id, label: 'Device ID', name: 'id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:id]),
        {id: :name, label: 'Device Name', name: 'name', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:device_name]),
        {id: :device_type_id, label: 'Device Type', name: 'device_type_id', choices: DEVICE_TYPES.map(&:deep_stringify_keys)}.merge(INVENTORY_DEFAULT_FIELDS[:device_type]),
        {id: :virtualsubtype_id, label: 'Virtual Subtype', name: 'virtualsubtype_id', choices: DEVICE_VIRTUAL_SUBTYPES.map(&:deep_stringify_keys)}.merge(INVENTORY_DEFAULT_FIELDS[:virtual_subtype]),
        {id: :physicalsubtype_id, label: 'Physical Subtype', name: 'physicalsubtype_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:physical_subtype]),
        {id: :user_id, label: 'Used By', name: 'user_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:user_id]),
        {id: :agent_id, label: 'Managed By', name: 'agent_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:agent_id]),
        {id: :group_id, label: 'Managed By Group', name: 'group_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:group_id]),
        {id: :department_id, label: 'Department', name: 'department_id', choices: [] }.merge(INVENTORY_DEFAULT_FIELDS[:department_id]),
        {id: :impact, label: 'Impact', name: 'impact', choices: IMPACT_FIELD_CHOICES}.merge(INVENTORY_DEFAULT_FIELDS[:impact])
    ]
end

  def expected_resource_reader_fields
    [
        {id: :id, label: 'Resource ID', name: 'id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:id]),
        {id: :name, label: 'Resource Name', name: 'name', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:resource_name]),
        {id: :user_id, label: 'Used By', name: 'user_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:user_id]),
        {id: :agent_id, label: 'Managed By', name: 'agent_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:agent_id]),
        {id: :group_id, label: 'Managed By Group', name: 'group_id', choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:group_id]),
        {id: :department_id, label: 'Department', name: 'department_id', choices: [] }.merge(INVENTORY_DEFAULT_FIELDS[:department_id]),
        {id: :impact, label: 'Impact', name: 'impact', choices: IMPACT_FIELD_CHOICES}.merge(INVENTORY_DEFAULT_FIELDS[:impact])
    ]
end

  def expected_asset_preview_reader_result(args = {})
    result = {'Asset ID' => args[:id] || 1,
     'Asset Name' => args[:name] || 'test asset 1',
     'Asset Type' => args[:asset_type_id_value] || 'Monitor',
     'Asset Type ID' => args[:asset_type_id] || 4,
     'Impact' => args[:impact] || 'low',
     'Used By ID' => args[:user_id],
     'Managed By ID' => args[:agent_id],
     'Managed By Group ID' => args[:group_id],
     'Department ID' => args[:department_id]
   }
    other_placeholder_attributes = additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id))
    merge_preview_fields(other_placeholder_attributes, result)
    result
  end

  def expected_resource_preview_reader_result(args = {})
    result = {'Resource ID' => args[:id] || 1,
     'Resource Name' => args[:name] || 'test resource 1',
     'Impact' => args[:impact] || 'low',
     'Used By ID' => args[:user_id],
     'Managed By ID' => args[:agent_id],
     'Managed By Group ID' => args[:group_id],
     'Department ID' => args[:department_id]
   }
    other_placeholder_attributes = additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id))
    merge_preview_fields(other_placeholder_attributes, result)
    result
  end

  def expected_device_preview_reader_result(args = {})
    result = {'Device ID' => args[:id] || 1,
     'Device Name' => args[:name] || 'test device 1',
     'Device Type' => ((Itam::Constants::DEVICE_TYPES_VALUE_BY_ID[args[:device_type_id]] rescue nil) || 'Physical'),
     'Device Type ID' => args[:device_type_id] || 2,
     'Physical Subtype' => args[:physicalsubtype] || 'Laptop',
     'Physical Subtype ID' => args[:physicalsubtype_id] || 14,
     'Virtual Subtype' => args[:virtualsubtype],
     'Virtual Subtype ID' => args[:virtualsubtype_id],
     'Impact' => args[:impact] || 'low',
     'Used By ID' => args[:user_id],
     'Managed By ID' => args[:agent_id],
     'Managed By Group ID' => args[:group_id],
     'Department ID' => args[:department_id]
   }
    other_placeholder_attributes = additional_placeholder_attributes(args.slice(:user_id, :agent_id, :department_id, :group_id))
    merge_preview_fields(other_placeholder_attributes, result)
    result
  end

  def merge_preview_fields(args, result)
    result['Used By'] = args['user_id_value']
    result['Used By Email'] = args['used_by_email']
    result['Managed By'] = args['agent_id_value']
    result['Managed By Email'] = args['managed_by_email']
    result['Managed By Group'] = args['group_id_value']
    result['Department'] = args['department_id_value']
  end
end
