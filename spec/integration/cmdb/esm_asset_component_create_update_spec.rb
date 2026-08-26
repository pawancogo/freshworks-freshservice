# frozen_string_literal: true

RSpec.describe 'ESM Asset Component Create & Update API', type: :request do
  include Integration::Assets::AssetsApiHelper
  include Integration::Cmdb::ProductApiHelper

  before_all do
    @account = make_account_current
    seed_cmdb_data
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  before { @account.make_current }

  let(:hardware_type) { @account.ci_types.find_by!(label: 'Hardware') }
  let(:computer_type) { @account.ci_types.find_by!(label: 'Computer') }
  let(:printer_type) { @account.ci_types.find_by!(label: 'Printer') }

  def create_computer_asset(name_prefix: 'CompAsset')
    create_asset_v2_with_product_type_fields(asset_type: computer_type, name_prefix: name_prefix)
  end

  def create_printer_asset(name_prefix: 'PrintAsset')
    create_asset_v2_with_product_type_fields(asset_type: printer_type, name_prefix: name_prefix)
  end

  # ──────────────────────────────────────────────
  # CREATE
  # ──────────────────────────────────────────────

  describe 'POST /api/v2/assets/:display_id/components' do
    context 'with Computer asset type' do
      it 'creates Processor component with single data entry', testID: '61693408' do
        display_id = create_computer_asset
        comp_data = [
          {
            'manufacturer' => 'Intel',
            'cpu_speed' => '2.1 GHz',
            'no_of_cores' => '4',
            'model' => 'Hexa',
            'socket' => '8',
            'cores_per_socket' => '2',
            'logical_processor' => '6',
            'hyperthread' => '5'
          }
        ]

        create_asset_component(display_id: display_id, component_type: 'Processor', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Processor')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end

      it 'creates Network Adapter component with multiple data entries', testID: '61693409' do
        display_id = create_computer_asset
        comp_data = [
          {
            'ip_addr' => '192.168.5.1',
            'mac_address' => '01:ab:23:cd:45:ef',
            'nic' => '192.168.5.2',
            'default_gateway' => '192.168.5.3',
            'network' => '1',
            'subnet_mask' => '255.255.255.0',
            'dhcp_enabled' => '1',
            'dhcp_server' => '192.168.5.0',
            'manufacturer' => 'Cisco',
            'model' => 'C350',
            'speed' => '1.1 GHz'
          },
          {
            'ip_addr' => '192.168.6.1',
            'mac_address' => '01:ab:23:cd:45:eg',
            'nic' => '192.168.6.2',
            'default_gateway' => '192.168.6.3',
            'network' => '1',
            'subnet_mask' => '255.255.255.0',
            'dhcp_enabled' => '1',
            'dhcp_server' => '192.168.6.0',
            'manufacturer' => 'Cisco',
            'model' => 'C350',
            'speed' => '1.1 GHz'
          }
        ]

        create_asset_component(display_id: display_id, component_type: 'Network Adapter', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Network Adapter')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end

      it 'creates Memory component with multiple data entries', testID: '61693410' do
        display_id = create_computer_asset
        comp_data = [
          { 'socket' => '4', 'capacity' => '8 GB', 'module_tag' => 'sam', 'memory_type' => 'RAM', 'model' => 'G300', 'manufacturer' => 'Intel', 'speed' => '2.1 GHz' },
          { 'socket' => '4', 'capacity' => '8 GB', 'module_tag' => 'sam', 'memory_type' => 'RAM', 'model' => 'G300', 'manufacturer' => 'Intel', 'speed' => '2.1 GHz' },
          { 'socket' => '4', 'capacity' => '8 GB', 'module_tag' => 'sam', 'memory_type' => 'RAM', 'model' => 'G300', 'manufacturer' => 'Intel', 'speed' => '2.1 GHz' }
        ]

        create_asset_component(display_id: display_id, component_type: 'Memory', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Memory')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end

      it 'creates Hard Disk component with single data entry', testID: '61693411' do
        display_id = create_computer_asset
        comp_data = [
          { 'model' => 'Sandisk S130', 'capacity' => '500 GB', 'manufacturer' => 'Sandisk', 'rpm' => '250' }
        ]

        create_asset_component(display_id: display_id, component_type: 'Hard Disk', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Hard Disk')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end

      it 'creates Logical Drive component with single data entry', testID: '61693412' do
        display_id = create_computer_asset
        comp_data = [
          { 'drive_name' => 'C:', 'drive_type' => 'Physical', 'file_type' => 'NTFS', 'capacity' => '250 GB', 'free_space' => '100 GB', 'mount_point' => 'C:' }
        ]

        create_asset_component(display_id: display_id, component_type: 'Logical Drive', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Logical Drive')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end

      it 'creates Datastore component with single data entry', testID: '61693413' do
        display_id = create_computer_asset
        comp_data = [
          { 'name' => 'Sample', 'type' => 'Physical', 'capacity' => '500 GB', 'freespace' => '250 GB', 'location' => 'C:' }
        ]

        create_asset_component(display_id: display_id, component_type: 'Datastore', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Datastore')
          expect(json.dig('component', 'component_data')).to match_array(comp_data)
        end
      end
    end

    # ──────────────────────────────────────────────
    # VALIDATION — invalid component_type
    # ──────────────────────────────────────────────

    context 'with invalid component_type' do
      it 'returns validation error for unrecognized component_type', testID: '61693420' do
        display_id = create_computer_asset
        comp_data = [
          { 'manufacturer' => 'Intel', 'cpu_speed' => '2.1 GHz', 'no_of_cores' => '4', 'model' => 'Hexa', 'socket' => '8', 'cores_per_socket' => '2', 'logical_processor' => '6', 'hyperthread' => '5' }
        ]

        create_asset_component(display_id: display_id, component_type: 'Invalid', component_data: comp_data, headers: headers)

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'field')).to eq('component_type')
          expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
        end
      end
    end

    context 'with duplicate component_type' do
      it 'returns validation error when component_type already exists on asset', testID: '61693421' do
        display_id = create_computer_asset
        first_data = [
          { 'manufacturer' => 'Intel', 'cpu_speed' => '2.1 GHz', 'no_of_cores' => '4', 'model' => 'Hexa', 'socket' => '8', 'cores_per_socket' => '2', 'logical_processor' => '6', 'hyperthread' => '5' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Processor', component_data: first_data, headers: headers)
        expect(response).to have_http_status(:ok)

        duplicate_data = [
          { 'manufacturer' => 'Apple', 'cpu_speed' => '3.1 GHz', 'no_of_cores' => '8', 'model' => 'Hexa', 'socket' => '16', 'cores_per_socket' => '4', 'logical_processor' => '12', 'hyperthread' => '10' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Processor', component_data: duplicate_data, headers: headers)

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json['description']).to eq('Validation failed')
          expect(json.dig('errors', 0, 'field')).to eq('component_type')
          expect(json.dig('errors', 0, 'message')).to eq('Components of type Processor are already present for this asset')
          expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
        end
      end
    end

    # ──────────────────────────────────────────────
    # MANDATORY FIELD VALIDATION
    # ──────────────────────────────────────────────

    context 'with mandatory fields only (Computer component types)' do
      it 'creates components with only mandatory fields for all Computer component types', testID: '61693422' do
        display_id = create_computer_asset

        computer_mandatory = {
          'Processor' => { required: %i[manufacturer model cpu_speed], all: %i[manufacturer cpu_speed no_of_cores model socket cores_per_socket logical_processor hyperthread] },
          'Memory' => { required: %i[manufacturer capacity model speed socket], all: %i[socket capacity module_tag memory_type model manufacturer speed] },
          'Network Adapter' => { required: %i[manufacturer model mac_address ip_addr], all: %i[ip_addr mac_address nic default_gateway network subnet_mask dhcp_enabled dhcp_server manufacturer model speed] },
          'Hard Disk' => { required: %i[capacity model], all: %i[model capacity manufacturer rpm] },
          'Logical Drive' => { required: %i[drive_name], all: %i[drive_name drive_type file_type capacity free_space mount_point] },
          'Datastore' => { required: %i[name capacity], all: %i[name type capacity freespace location] }
        }

        aggregate_failures do
          computer_mandatory.each do |component_type, config|
            mandatory_data = config[:required].each_with_object({}) do |field, hash|
              hash[field.to_s] = (field == :capacity) ? '50' : SecureRandom.hex(2)
            end

            create_asset_component(display_id: display_id, component_type: component_type, component_data: [mandatory_data], headers: headers)

            expect(response).to have_http_status(:ok), "Expected 200 for #{component_type}, got #{response.status}: #{response.body}"
            json = JSON.parse(response.body)
            expect(json.dig('component', 'id')).to be_a(Integer)
            expect(json.dig('component', 'component_type')).to eq(component_type)
            expect(json.dig('component', 'component_data')).to match_array([mandatory_data])
          end
        end
      end
    end

    context 'with missing mandatory fields (SNMP component types)' do
      it 'returns validation errors when mandatory fields are missing for SNMP component types', testID: '61693423' do
        display_id = create_printer_asset

        snmp_mandatory = {
          'Interface' => { required: %i[name type], optional: %i[mac_address speed admin_status operator_status] },
          'Input Units' => { required: %i[name type], optional: %i[max_capacity current_level] },
          'Output Units' => { required: %i[name type], optional: %i[max_capacity current_level] },
          'Marker Supply Units' => { required: %i[name type], optional: %i[max_capacity current_level] }
        }

        aggregate_failures do
          snmp_mandatory.each do |component_type, config|
            optional_data = config[:optional].each_with_object({}) do |field, hash|
              hash[field.to_s] = SecureRandom.hex(2)
            end

            create_asset_component(display_id: display_id, component_type: component_type, component_data: [optional_data], headers: headers)

            expect(response).to have_http_status(:bad_request), "Expected 400 for #{component_type}, got #{response.status}: #{response.body}"
            json = JSON.parse(response.body)
            expect(json['description']).to eq('Validation failed')
            config[:required].each do |field|
              error = json['errors'].find { |e| e['field'] == field.to_s }
              expect(error).to be_present, "Expected error for field '#{field}' in #{component_type}"
              expect(error['message']).to eq('This field cannot be empty')
              expect(error['code']).to eq('missing_field')
            end
          end
        end
      end
    end
  end

  # ──────────────────────────────────────────────
  # UPDATE
  # ──────────────────────────────────────────────

  describe 'PUT /api/v2/assets/:display_id/components/:id' do
    context 'with Printer/SNMP asset type' do
      it 'updates Interface component with single data entry', testID: '61693414' do
        display_id = create_printer_asset
        create_data = [
          { 'name' => 'Wifi', 'mac_address' => '12:ab:34:cd:56', 'speed' => '3.1 GHz', 'type' => 'DHCP', 'admin_status' => 'Idle', 'operator_status' => 'Idle' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Interface', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'name' => 'LAN', 'mac_address' => '89:ab:34:cd:56', 'speed' => '4.1 GHz', 'type' => 'Static', 'admin_status' => 'Connected', 'operator_status' => 'Connected' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Interface')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end

      it 'updates Input Units component with multiple data entries', testID: '61693415' do
        display_id = create_printer_asset
        create_data = [
          { 'name' => 'Tray 1', 'type' => '3', 'max_capacity' => '500', 'current_level' => '200' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Input Units', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'name' => 'Tray 1', 'type' => '3', 'max_capacity' => '500', 'current_level' => '200' },
          { 'name' => 'Tray 2', 'type' => '3', 'max_capacity' => '600', 'current_level' => '300' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Input Units')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end

      it 'updates Output Units component with multiple data entries', testID: '61693416' do
        display_id = create_printer_asset
        create_data = [
          { 'name' => 'OutTray 1', 'type' => '3', 'max_capacity' => '500', 'current_level' => '200' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Output Units', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'name' => 'OutTray 2', 'type' => '3', 'max_capacity' => '400', 'current_level' => '200' },
          { 'name' => 'OutTray 3', 'type' => '3', 'max_capacity' => '400', 'current_level' => '200' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Output Units')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end

      it 'updates Marker Supply Units component with single data entry', testID: '61693417' do
        display_id = create_printer_asset
        create_data = [
          { 'name' => 'MSUTray 1', 'type' => '3', 'max_capacity' => '700', 'current_level' => '500' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Marker Supply Units', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'name' => 'MSUTray 2', 'type' => '3', 'max_capacity' => '750', 'current_level' => '550' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Marker Supply Units')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end
    end

    context 'with Computer asset type' do
      it 'updates Processor component with single data entry', testID: '61693418' do
        display_id = create_computer_asset
        create_data = [
          { 'manufacturer' => 'Intel', 'cpu_speed' => '2.1 GHz', 'no_of_cores' => '4', 'model' => 'Hexa', 'socket' => '8', 'cores_per_socket' => '2', 'logical_processor' => '6', 'hyperthread' => '5' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Processor', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'manufacturer' => 'Apple', 'cpu_speed' => '3.1 GHz', 'no_of_cores' => '8', 'model' => 'Gamma', 'socket' => '16', 'cores_per_socket' => '4', 'logical_processor' => '12', 'hyperthread' => '10' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Processor')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end

      it 'updates Network Adapter component with multiple data entries', testID: '61693419' do
        display_id = create_computer_asset
        create_data = [
          { 'ip_addr' => '192.168.5.1', 'mac_address' => '01:ab:23:cd:45:ef', 'nic' => '192.168.5.2', 'default_gateway' => '192.168.5.3', 'network' => '1', 'subnet_mask' => '255.255.255.0', 'dhcp_enabled' => '1', 'dhcp_server' => '192.168.5.0', 'manufacturer' => 'Cisco', 'model' => 'C350', 'speed' => '1.1 GHz' },
          { 'ip_addr' => '192.168.6.1', 'mac_address' => '01:ab:23:cd:45:eg', 'nic' => '192.168.6.2', 'default_gateway' => '192.168.6.3', 'network' => '1', 'subnet_mask' => '255.255.255.0', 'dhcp_enabled' => '1', 'dhcp_server' => '192.168.6.0', 'manufacturer' => 'Cisco', 'model' => 'C350', 'speed' => '1.1 GHz' }
        ]
        create_asset_component(display_id: display_id, component_type: 'Network Adapter', component_data: create_data, headers: headers)
        expect(response).to have_http_status(:ok)
        component_id = JSON.parse(response.body).dig('component', 'id')

        update_data = [
          { 'ip_addr' => '192.168.10.1', 'mac_address' => '99:ab:23:cd:45:ef', 'nic' => '192.168.10.2', 'default_gateway' => '192.168.10.3', 'network' => '1', 'subnet_mask' => '255.255.255.0', 'dhcp_enabled' => '0', 'dhcp_server' => '192.168.5.0', 'manufacturer' => 'Cisco', 'model' => 'C350', 'speed' => '1.1 GHz' },
          { 'ip_addr' => '192.168.11.1', 'mac_address' => '98:ab:23:cd:45:eg', 'nic' => '192.168.11.2', 'default_gateway' => '192.168.10.3', 'network' => '1', 'subnet_mask' => '255.255.255.0', 'dhcp_enabled' => '0', 'dhcp_server' => '192.168.6.0', 'manufacturer' => 'Cisco', 'model' => 'C350', 'speed' => '1.1 GHz' }
        ]
        update_asset_component(display_id: display_id, component_id: component_id, component_data: update_data, headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        aggregate_failures do
          expect(json.dig('component', 'id')).to be_a(Integer)
          expect(json.dig('component', 'component_type')).to eq('Network Adapter')
          expect(json.dig('component', 'component_data')).to match_array(update_data)
        end
      end
    end
  end

  private

  def create_asset_v2_with_product_type_fields(asset_type:, name_prefix:)
    product_id = create_esm_product_for_asset(asset_type: asset_type, name_prefix: name_prefix)
    create_esm_asset_v2_with_product(product_id: product_id, asset_type: asset_type, name_prefix: name_prefix)
  end

  def create_esm_product_for_asset(asset_type:, name_prefix:)
    product_json = create_product(
      name: "#{name_prefix}_prod_#{SecureRandom.hex(4)}",
      asset_type_id: asset_type.id,
      headers: cookie_headers
    )
    expect(response).to have_http_status(:created)
    product_json.dig('product', 'id')
  end

  def create_esm_asset_v2_with_product(product_id:, asset_type:, name_prefix:)
    create_asset_v2(
      name: "#{name_prefix}_#{SecureRandom.hex(4)}",
      asset_type_id: asset_type.id,
      type_fields: esm_hardware_type_fields(product_id),
      headers: headers
    )
    expect(response).to have_http_status(:created)
    JSON.parse(response.body).dig('asset', 'display_id')
  end

  def esm_hardware_type_fields(product_id)
    hw_id = hardware_type.id
    {
      "product_#{hw_id}" => product_id,
      "asset_state_#{hw_id}" => 'In Use'
    }
  end

  def seed_cmdb_data
    seed_ci_types unless @account.ci_types.exists?(label: 'Hardware')
    seed_config_item_sources unless Cmdb::ConfigItemSource.exists?(account_id: @account.id)
  end

  def seed_ci_types
    filter = Itil::FeatureConstants::FS_FIXTURES.select { |f| f =~ /^850_/ }
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, filter)
  end

  def seed_config_item_sources
    authors = Cmdb::CmdbHelper::AUTHORS_LABEL.values
    index = 0
    while index < authors.size
      author = authors[index]
      Cmdb::ConfigItemSource.find_or_create_by!(account_id: @account.id, value: author) do |src|
        src.default = 1
        src.position = index + 1
        src.visible = 1
      end
      index += 1
    end
  end
end
