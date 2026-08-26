# frozen_string_literal: true
module Itam
  module ReaderTestHelper
    private

    def build_itam_asset_data
      {
        'notes' => '',
        'workspace_id' => 2,
        'asset_id' => 18,
        'asset_state' => '',
        'custom_fields' => [],
        'asset_no' => '',
        'asset_purchases' => [],
        'width_ratio_raw' => 2520,
        'serial_no' => '',
        'impact' => 'low',
        'usage_type' => 'permanent',
        'category' => nil,
        'service_level' => 'In Service',
        'name' => 'Asset1',
        'width_ratio' => '1',
        'type' => 'Monitor'
    }
    end

    def build_itam_assets_index_response
      {
        'assets' => [
          build_itam_asset_data,
          {
            'notes' => '', 'workspace_id' => 2,
            'asset_id' => 19, 'asset_state' => '',
            'custom_fields' => [], 'asset_no' => '',
            'asset_purchases' => [], 'width_ratio_raw' => 2520, 'serial_no' => '',
            'impact' => 'low', 'usage_type' => 'permanent',
            'category' => nil, 'service_level' => 'In Service',
            'name' => 'Asset2', 'width_ratio' => '1',
            'type' => 'Monitor'
        },
        {
          'notes' => '', 'workspace_id' => 2,
          'asset_id' => 20, 'asset_state' => '',
          'custom_fields' => [], 'asset_no' => '',
          'asset_purchases' => [], 'width_ratio_raw' => 2520,
          'serial_no' => '', 'impact' => 'low',
          'usage_type' => 'permanent', 'category' => nil,
          'service_level' => 'In Service', 'name' => 'Asset3',
          'width_ratio' => '1', 'type' => 'Monitor'
      }
        ],
      "meta": {
          "page": 1, "per_page": 100, "total_count": 3
       }
      }
    end

    def build_itam_business_service_data
      {
              'business_app_owner_id' => nil,
              'business_app_owner' => nil,
              'vendor_id' => nil,
              'description' => '',
              'dr_time_goal' => '',
              'migration_group_id' => nil,
              'technical_app_owner' => nil,
              'criticality' => nil,
              'notes' => '',
              'name' => 'Business Service1',
              'app_type' => 'Commercial Off the Shelf (COTS)',
              'app_type_id' => 1,
              'criticality_id' => nil,
              'service_level' => nil,
              'cust_owner_id' => nil,
              'is_contains_pii' => false,
              'last_changed' => '2025-07-01T13:01:02.998508Z',
              'is_internet_accessible' => false,
              'tags' => [],
              'created' => '2025-07-01T13:01:02.998500Z',
              'cust_owner' => nil,
              'dr_point_goal' => '',
              'migration_group' => nil,
              'service_level_id' => nil,
              'businessapp_id' => 18,
              'technical_app_owner_id' => nil,
              'custom_fields' => []
          }
  end

    def build_itam_business_services_index_response
      {
        'businessapps' => [
          build_itam_business_service_data,
          {
              'business_app_owner_id' => nil, 'business_app_owner' => nil, 'vendor_id' => nil,
              'description' => '', 'dr_time_goal' => '', 'migration_group_id' => nil,
              'technical_app_owner' => nil, 'criticality' => nil, 'notes' => '',
              'name' => 'Business Service2', 'app_type' => 'Commercial Off the Shelf (COTS)', 'app_type_id' => 1,
              'criticality_id' => nil, 'service_level' => nil, 'cust_owner_id' => nil,
              'is_contains_pii' => false, 'last_changed' => '2025-07-01T13:01:02.998508Z', 'is_internet_accessible' => false,
              'tags' => [], 'created' => '2025-07-01T13:01:02.998500Z', 'cust_owner' => nil,
              'dr_point_goal' => '', 'migration_group' => nil, 'service_level_id' => nil,
              'businessapp_id' => 19, 'technical_app_owner_id' => nil, 'custom_fields' => []
          },
        {
              'business_app_owner_id' => nil, 'business_app_owner' => nil, 'vendor_id' => nil,
              'description' => '', 'dr_time_goal' => '', 'migration_group_id' => nil,
              'technical_app_owner' => nil, 'criticality' => nil, 'notes' => '',
              'name' => 'Business Service3', 'app_type' => 'Commercial Off the Shelf (COTS)', 'app_type_id' => 1,
              'criticality_id' => nil, 'service_level' => nil, 'cust_owner_id' => nil,
              'is_contains_pii' => false, 'last_changed' => '2025-07-01T13:01:02.998508Z', 'is_internet_accessible' => false,
              'tags' => [], 'created' => '2025-07-01T13:01:02.998500Z', 'cust_owner' => nil,
              'dr_point_goal' => '', 'migration_group' => nil, 'service_level_id' => nil,
              'businessapp_id' => 20, 'technical_app_owner_id' => nil, 'custom_fields' => []
          }
        ],
      'meta' => {
          'page' => 1, 'per_page' => 100, 'total_count' => 3
      }
      }
    end

    def build_itam_device_data
      {
        'asset_no' => '',
        'serial_no' => 'VMWARE-42 1A 25 12 C0 50 86 70-12 E4 A3 4F C8 2F 34 F6',
        'name' => 'WIN10WD01FL1084',
        'device_id' => 18,
        'type_id' => 3,
        'device_url' => '/api/2.0/devices/18/',
        'type' => 'virtual',
        'uuid' => ''
      }
  end

    def build_itam_devices_index_response
      {
        'devices' => [
          build_itam_device_data,
          {
            'asset_no' => 'A001',
            'serial_no' => 'SN123456789',
            'name' => 'SERVER01',
            'device_id' => 19,
            'type_id' => 1,
            'device_url' => '/api/2.0/devices/19/',
            'type' => 'physical',
            'uuid' => 'uuid-123'
          },
          {
            'asset_no' => 'A002',
            'serial_no' => 'SN987654321',
            'name' => 'LAPTOP01',
            'device_id' => 20,
            'type_id' => 2,
            'device_url' => '/api/2.0/devices/20/',
            'type' => 'laptop',
            'uuid' => 'uuid-456'
          }
        ],
        'total_count' => 3
      }
    end

    def build_itam_resource_data
      {
              'root_resource' => nil,
              'cloud_infra_id' => nil,
              'zones' => nil,
              'id' => 18,
              'vendor_custom_fields' => nil,
              'notes' => nil,
              'category' => nil,
              'first_added' => '2025-09-04T07:09:45.349442Z',
              'service_level' => nil,
              'last_changed' => '2025-09-04T07:09:45.349442Z',
              'root_resource_identifier' => nil,
              'vendor_resource_type' => nil,
              'tags' => [],
              'root_resource_id' => nil,
              'is_licensed' => false,
              'region' => nil,
              'vendor_resource_subtype' => nil,
              'identifier' => nil,
              'service_level_id' => nil,
              'resource_name' => 'Resource1',
              'custom_fields' => [],
              'last_edited' => '2025-09-04T07:09:45.349442Z',
              'in_service' => true
          }
  end

    def build_itam_resources_index_response
      {
        'resource' => [
          build_itam_resource_data,
          {
              'root_resource' => nil, 'cloud_infra_id' => nil, 'zones' => nil,
              'id' => 19, 'vendor_custom_fields' => nil, 'notes' => nil,
              'category' => nil, 'first_added' => '2025-09-04T07:09:45.349442Z', 'service_level' => nil,
              'last_changed' => '2025-09-04T07:09:45.349442Z', 'root_resource_identifier' => nil, 'vendor_resource_type' => nil,
              'tags' => [], 'root_resource_id' => nil, 'is_licensed' => false,
              'region' => nil, 'vendor_resource_subtype' => nil, 'identifier' => nil,
              'resource_name' => 'Resource2', 'service_level_id' => nil,
              'custom_fields' => [], 'last_edited' => '2025-09-04T07:09:45.349442Z', 'in_service' => true
          },
        {
              'root_resource' => nil, 'cloud_infra_id' => nil, 'zones' => nil,
              'id' => 20, 'vendor_custom_fields' => nil, 'notes' => nil,
              'category' => nil, 'first_added' => '2025-09-04T07:09:45.349442Z', 'service_level' => nil,
              'last_changed' => '2025-09-04T07:09:45.349442Z', 'root_resource_identifier' => nil, 'vendor_resource_type' => nil,
              'tags' => [], 'root_resource_id' => nil, 'is_licensed' => false,
              'region' => nil, 'vendor_resource_subtype' => nil, 'identifier' => nil,
              'resource_name' => 'Resource3', 'service_level_id' => nil,
              'custom_fields' => [], 'last_edited' => '2025-09-04T07:09:45.349442Z', 'in_service' => true
          }
        ],
      'meta' => {
          'page' => 1, 'per_page' => 100, 'total_count' => 3
      }
      }
    end

    def build_itam_asset_type_data
      {
        'id' => 18,
        'default' => true,
        'name' => 'projector'
     }
    end

    def build_itam_asset_types_index_response
      {
        'meta' => {
          'page' => 1, 'per_page' => 100, 'total_count' => 3
         },
        'asset_types' => [
        build_itam_asset_type_data,
        {
            'id' => 19,
            'default' => true,
            'name' => 'cable modem'
        },
        {
            'id' => 20,
            'default' => true,
            'name' => 'fax machine'
        }
      ]
     }
    end

    def build_itam_physical_subtype_data
      {
            'blade_chassis' => false,
            'storage_room' => true,
            'name' => 'generic',
            'server_room' => false,
            'physical_subtype_id' => 18,
            'rack' => false,
            'building' => true,
            'system_generated_subtype' => true
        }
    end

    def build_itam_physical_subtypes_index_response
      {
    'meta' => {
        'page' => 1,
        'total_count' => 17,
        'per_page' => 100
    },
    'physical_subtypes' => [
        build_itam_physical_subtype_data,
        {
            'blade_chassis' => false,
            'storage_room' => true,
            'name' => 'blade',
            'server_room' => false,
            'physical_subtype_id' => 19,
            'rack' => false,
            'building' => true,
            'system_generated_subtype' => true
        },
        {
            'blade_chassis' => false,
            'storage_room' => true,
            'name' => 'rackable',
            'server_room' => false,
            'physical_subtype_id' =>  20,
            'rack' => true,
            'building' => true,
            'system_generated_subtype' =>  true
        }]
      }
    end

    def build_default_query_params
      {
        page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
        per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
      }
    end

    def build_custom_query_params
      {
        page: options[:page],
        per_page: options[:per_page],
        filter: options[:filter]
      }
    end
  end
end
