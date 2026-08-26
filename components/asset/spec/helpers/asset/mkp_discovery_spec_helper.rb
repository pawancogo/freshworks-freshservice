# frozen_string_literal: true
module Asset
  module MkpDiscoverySpecHelper
    def get_ci_type_fields
      Cmdb::CiType.computer.path_field_objs.each_with_object({}) do |field, hsh|
        hsh[field.field_type.to_sym] = field.name.to_sym
      end
    end

    # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength
    def common_payload(get_ci_type_fields, default_name, serial_number, mkp_id = false, asset_state = false)
      payload =
        {
          'metadata': {
            'origin': 'dash',
            'category': 'CLOUD_DISCOVERY',
            'sub_category': 'TANIUM',
            'action': 'TANIUM_COMPUTER',
            'started_at': Time.zone.now - 5,
            'trace_id': 'rp1zg8cr5xx7qkreb3z4qnvw1',
            'account_id': Account.current.id,
            'payload_type': 'TANIUM_COMPUTER',
            'job_id': SecureRandom.hex,
            'page_index': 'END',
            'transaction_id': SecureRandom.hex,
            'config_id': SecureRandom.hex,
            'app_id': SecureRandom.hex,
            'tenant_id': 1,
            'fs_domain': 'freshmkp-syncfit.freshmkp.com',
            'provider_ref_id': 'tk-freshworks-api.titankube.com',
            'is_sync_status_enabled': true,
            'is_hagrid_payload': true
          },
          'payload':[
            [
              {
                'type': 'TANIUM_COMPUTER',
                'data': {
                  'name': default_name ? nil : SecureRandom.hex,
                  'impact': 'low',
                  'asset_tag': SecureRandom.hex,
                  'description': SecureRandom.hex,
                  'end_of_life': Time.zone.now + 10,
                  'location_id': Account.current.cmdb_locations.first.name,
                  'group_id': Account.current.groups.first.name,
                  'agent_id': Account.current.agents.first.email,
                  'user_id': Account.current.requesters.first.email,
                  'assigned_on': Time.zone.now,
                  'level_field_attributes': {
                    "#{get_ci_type_fields[:default_product]}": account.itil_product_vendors.first.product.name,
                    "#{get_ci_type_fields[:default_vendor]}": account.itil_product_vendors.first.vendor.name,
                    "#{get_ci_type_fields[:default_warranty]}": Time.zone.now + 10,
                    "#{get_ci_type_fields[:default_domain]}": 'Test Domain',
                    "#{get_ci_type_fields[:default_cost]}": '999789',
                    "#{get_ci_type_fields[:default_acquisition_date]}": Time.zone.now - 10,
                    "#{get_ci_type_fields[:default_warranty_expiry_date]}": Time.zone.now + 12,
                    "#{get_ci_type_fields[:default_os_service_pack]}": '172.34.56',
                    "#{get_ci_type_fields[:default_disk_space]}": 17179869184,
                    "#{get_ci_type_fields[:default_cpu_speed]}": 2600000000,
                    "#{get_ci_type_fields[:default_cpu_core_count]}": 15,
                    "#{get_ci_type_fields[:default_mac_address]}": '172.34.56',
                    "#{get_ci_type_fields[:default_uuid]}": 'SEXRDCTFYVG12345678wert45XECRVT',
                    "#{get_ci_type_fields[:default_hostname]}": 'GOOGLE',
                    "#{get_ci_type_fields[:default_computer_ip_address]}": '172.34.56',
                    "#{get_ci_type_fields[:default_last_login_by]}": Time.zone.now - 1,
                    "#{get_ci_type_fields[:default_serial_number]}": serial_number,
                    'depreciation_id': 'DB-5',
                    'salvage': 45
                  },
                  "applications": [
                    {
                      'name': 'NewApp',
                      'path': 'App/Contents/Info',
                      'version': '1.1.0',
                      'shortVersion': '1.1.0'
                    },
                    {
                      'name': '50onPaletteServer',
                      'path': 'Apple',
                      'version': '1.1.0',
                      'shortVersion': '1.1.0'
                    }
                  ]
                }
              }
            ]
          ]
        }
      mkp_id ? payload[:payload][0][0][:data][:id] = SecureRandom.hex : nil
      asset_state ? payload[:payload][0][0][:data][:level_field_attributes][get_ci_type_fields[:default_asset_state]] = 'In Stock' : nil
      payload
    end
  end
end
