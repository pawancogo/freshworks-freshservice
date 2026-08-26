# frozen_string_literal: true
module Cmdb
  module Client
    class CloudCiService
      include Cmdb::CmdbHelper
      include Cmdb::Client::SerialNumberHandler
      include Cmdb::Discovery::DiscoveryHelper
      include Asset::CloudDiscovery::CloudDiscoveryConstants

      attr_reader :account, :provider, :discovery_author, :ci_type, :cloud_ci_type, :cloud_ci, :item, :ci_id, :device_info, :prefix, :mac_address, :disk_space, :no_of_cores, :cpu_speed, :asset_state, :manufacturer_name, :product, :update_alias_name, :client, :compute_aws_vm_ci_type, :compute_azure_vm_ci_type, :compute_vmware_vcenter_vm_ci_type, :compute_vmware_vcenter_host_ci_type, :computer_ci_type, :hardware_ci_type, :server_ci_type, :compute_host_ci_type, :vmware_server_ci_type, :compute_cloud_instance_id

      HOST_STATE = 'Powered On'.freeze
      COMPUTE_STATE = 'Running'.freeze

      def initialize(args)
        @account = args[:current_account]
        @item = args[:client_data_hash]
        @provider = Cmdb::Client::CloudProviderIdentifier.new({ item_data: item, serial_number: filter_serial_number(item['Device']['serial_number']&.strip) }).provider
        @discovery_author = args[:discovery_author]
        @ci_id = args[:ci_id]
        @device_info = Cmdb::Client::DeviceInfoProvider.new(item)
        @cloud_ci = Cmdb::ConfigItem.find_by(id: ci_id) if ci_id.present?
        @new_hierarchy = !args[:process_sw]
        @prefix = @new_hierarchy ? 'compute_' : ''
        @cloud_ci_type = @new_hierarchy ? Cmdb::CiType.computer : Cmdb::CiType.cloud
        @compute_cloud_instance_id = args[:client_data_hash].dig('CloudInfo', 'instance_id')
      end

      def call
        if update_only_software_installations?
          update_software_installations if item.key?("Softwares")
          set_last_updated_source
          set_identifier_hash_values
          @cloud_ci.level_field_attributes = { "cloud_last_audit_date_#{cloud_ci_type.id}" => item["Device"]["last_audit_time"] || get_audit_date(item["AuditInfo"]) }
          @cloud_ci.from_discovery = true
          @cloud_ci.save!
        else # create / update cloud asset and update software installations
          @ci_type = ci_id.present? ? cloud_ci.ci_type : fetch_ci_type_from_provider
          return unless ci_type
          enable_ci_type_and_ancestors if ci_type.disabled?
          upsert_cloud_ci
        end
        cloud_ci
      end

      private

      def upsert_cloud_ci
        init_cloud_ci_types
        build_ci_or_update ci_id
        return unless @cloud_ci.save!
        create_components if @item["Components"].present?
        create_virtual_machines if @item["virtual_machines"].present? && compute_vmware_vcenter_host_ci_type?
        update_software_installations if @item.key?("Softwares")
      end

      def enable_ci_type_and_ancestors
        @ci_type.enable_ancestors
      end

      def update_only_software_installations?
        ci_id.present? && !@new_hierarchy
      end

      def fetch_ci_type_from_provider
        if NATIVE_DISCOVERY_SUPPORTED_CLOUD_PROVIDERS.include?(provider)
          provider_to_ci_type = item.key?("virtual_machines") ? "#{prefix}#{provider.downcase}_host" : "#{prefix}#{provider.downcase}_vm"
          Cmdb::CiType::ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[provider_to_ci_type.to_sym]]
        else
          Rails.logger.error "The provider type - #{provider} is not supported for the native cloud discovery for the account  #{account.id}"
          return
        end
      end

      def init_cloud_ci_types
        asset_types_object = Cmdb::CiType.ci_types_by_ref_id_cache
        %w[compute_aws_vm compute_azure_vm compute_vmware_vcenter_vm compute_vmware_vcenter_host computer hardware server vmware_server compute_host].each { |type_name| instance_variable_set("@#{type_name}_ci_type", asset_types_object[Cmdb::CmdbConstants::CI_TYPES[type_name.to_sym]]) }
      end

      def update_software_installations
        os_type = discovery_author.is_a?(Itil::ScanAgent) ? discovery_author.os_type : nil
        is_non_linux_machine = non_linux_machine?(device_info.os_name, os_type)
        return unless allow_software_discovery?(account, is_non_linux_machine)
        upsert_installations = Cmdb::Discovery::InstalledApplicationsUpsert.call(cloud_ci, item, true)
        Rails.logger.error "Error in updating software installation for cloud_ci with id: #{cloud_ci.id} of the account #{account.id} - #{upsert_installations[:error]}" if !upsert_installations[:success]
      end

      def build_ci_or_update(ci_id)
        ci_id.nil? ? build_ci : update_ci
        set_root_level_fields
        set_hardware_fields
        set_identifier_hash_values
      end

      def build_ci
        ci_name = get_name(item)
        @cloud_ci = @ci_type.config_items.build(name: ci_name)
        @cloud_ci.author_id = discovery_author.id
        @cloud_ci.author_type = Cmdb::CmdbHelper::AUTHORS_LABEL.invert[RequestStore.store[:discovery_author]]
        @cloud_ci.description = item['Device']['description'] if item['Device']['description'].present?
        @asset_state = IN_USE
      end

      def update_ci
        ci_name = get_name(item)
        if !asset_touched_by_cloud_discovery? && overwrite_asset_name?(account.id, @cloud_ci, ci_name)
          @cloud_ci.name = ci_name
          @update_alias_name = true
        end
        @ci_type = @cloud_ci.ci_type
        @cloud_ci.description = item['Device']['description'] if item['Device']['description'].present? && @cloud_ci.description.blank?
      end

      def asset_touched_by_cloud_discovery?
        (NATIVE_DISCOVERY_SUPPORTED_CLOUD_TYPE_AUTHOR_LABELS & cloud_ci.sources.pluck(:value)).present?
      end

      def set_root_level_fields
        ci_name = get_name(item)
        @cloud_ci.asset_tag = item['Device']['asset_tag'] if item['Device']['asset_tag'].present?
        @cloud_ci.assigned_on_date, @cloud_ci.assigned_on_time = Time.zone.today, Time.zone.now.beginning_of_minute unless @cloud_ci.assigned_on
        @cloud_ci.location_id = discovery_author.location_id if discovery_author.is_a?(Itil::Probe) && @cloud_ci.location_id.blank?
        @cloud_ci.alias_name = "#{ci_name}_#{account.id}" if @cloud_ci.alias_name.blank? || update_alias_name
        @cloud_ci.from_discovery = true
        set_last_updated_source
        set_user_info if account.features_included?(:discovery_auto_assignment)
      end

      def set_user_info
        set_user
        set_department
      end

      def set_user
        user = nil
        if item['user'].try(:[], 'sAMAccountName').present? && (item['user']['fqdnDomain'].present? || item['user']['netbiosDomain'].present?) # Probe and scan agent use item['user']
          domain_names = [item['user']['fqdnDomain'], item['user']['netbiosDomain']].reject { |d_name| d_name.blank? }
          user = account.ad_users.where(["itil_ad_users.login_name = ? AND itil_domains.name in (?) AND itil_ad_users.`admin` = ?", item['user']['sAMAccountName'], domain_names, false]).
          joins(:itil_domain, :user).where("users.deleted = ? AND users.blocked = ?", false, false).order("updated_at DESC").first.try(:user)
        end
        @cloud_ci.user = user if user
      end

      def set_department
        if @cloud_ci.department_id.blank? && item['department'].present?
          @cloud_ci.department_id = Itil::Department.select("id").where(["name=?", item['department'].strip]).first.try(:id)
        elsif @cloud_ci.user_id.present? && item['department'].blank?
          set_department_by_user
        end
      end

      def set_department_by_user
        user_depts = @cloud_ci.user.departments.select('itil_departments.id').map(&:id)
        @cloud_ci.department_id = user_depts.first if user_depts.size == 1
        return unless (user_depts.size > 1 || user_depts.empty?) && @cloud_ci.department_id.present?
        @cloud_ci.department_id = nil unless user_depts.include?(@cloud_ci.department_id)
      end

      def set_hardware_fields
        set_manufacturer
        set_location
        set_level_value_from_component @item["Components"] if @item["Components"].present?
        @cloud_ci.level_field_attributes = set_level_fields
      end

      def set_manufacturer
        model_name, @manufacturer_name = fetch_model_and_manufacturer
        assign_product_and_ci_type(model_name) if model_name.present?
        return unless @product.present? && @manufacturer_name.present? && !@product.manufacturer.eql?(manufacturer_name)
        ((@product.manufacturer = manufacturer_name) && @product.save!)
      end

      def fetch_model_and_manufacturer
        if compute_asset_type?
          if compute_azure_vm_ci_type?
            [COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AZURE_VM'][:product_name], COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AZURE_VM'][:manufacturer]]
          elsif compute_aws_vm_ci_type?
            [COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AWS_VM'][:product_name], COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AWS_VM'][:manufacturer]]
          elsif compute_vmware_vcenter_vm_ci_type?
            [COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_VMWARE_VCENTER_VM'][:product_name], COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_VMWARE_VCENTER_VM'][:manufacturer]]
          else # compute_vmware_vcenter_host_ci_type
            [COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_VMWARE_VCENTER_HOST'][:product_name], COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_VMWARE_VCENTER_HOST'][:manufacturer]]
          end
        else # fetch model and manufacturer from payload for assets other than compute
          [ item["Device"]["model"] && item["Device"]["model"].strip, item["Device"]["manufacturer"] && item["Device"]["manufacturer"].strip ]
        end
      end

      def assign_product_and_ci_type(model_name)
        set_compute_product(model_name) and return if compute_asset_type?
        @product = account.itil_products.find_by(name: model_name)
        if @product && @ci_type.subtree_ids.include?(@product.ci_type_id)
          @ci_type = @cloud_ci.ci_type = @product.ci_type
        elsif @product.blank?
          @ci_type.enable_ancestors if @ci_type.disabled
          @product = @ci_type.products.create(name: model_name, manufacturer: manufacturer_name )
        end
      end

      def set_compute_product(model_name) # find product or create product with asset type as mentioned in the constant COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING
        @product = account.itil_products.find_by(name: model_name)
        return if @product.present?
        root_compute = root_compute_asset_type
        root_compute.enable_ancestors if root_compute.disabled
        @product = root_compute.products.create(name: model_name, manufacturer: manufacturer_name )
      end

      def root_compute_asset_type
        if compute_azure_vm_ci_type?
          @compute_azure_vm_ci_type
        elsif compute_aws_vm_ci_type?
          @compute_aws_vm_ci_type
        elsif compute_vmware_vcenter_vm_ci_type?
          @compute_vmware_vcenter_vm_ci_type
        else # compute_vmware_vcenter_host_ci_type
          @compute_vmware_vcenter_host_ci_type
        end
      end

      def create_components
        components_to_save = @item["Components"]
        components_by_type = @cloud_ci.cmdb_components.blank? ? {} : @cloud_ci.cmdb_components.index_by(&:component_type)
        components_to_save.each do |c_key, c_value|
          begin
            c_type = Cmdb::Component::COMP_CONFIG[c_key.to_sym].try(:[], :id)
            if c_type && c_value.present?
              component = (components_by_type[c_type] || @cloud_ci.cmdb_components.build(component_type: c_type))
              component.data_set_attr, component.from_discovery = c_value, true
              component.save! if component.changed?
            end
          rescue => e
            Rails.logger.error "Exception while creating components #{e.message} : #{e.backtrace}"
          end
        end
      end

      def create_virtual_machines
        begin
          vms = @item["virtual_machines"]
          virtual_machines = @cloud_ci.cmdb_virtual_machine || @cloud_ci.build_cmdb_virtual_machine
          virtual_machines.data_set_attr = vms
          puts ">>> #{virtual_machines.data_set_attr.class}"
          virtual_machines.save!
        rescue => e
          Rails.logger.error "Exception while creating virtual machines #{e.message} : #{e.backtrace}"
        end
      end

      def set_location
        return unless @cloud_ci.location_id.blank? && @item['Device']['location'].present?
        @cloud_ci.location_id = account.cmdb_locations.select("id").where(["name = ?", item["Device"]["location"]]).first.try(:id)
      end

      def set_level_fields
        level_field_hash = {}
        level_field_hash.merge!(hardware_fields)
        level_field_hash.merge!(computer_fields)
        level_field_hash.merge!(compute_azure_vm_fields) if compute_azure_vm_ci_type?
        level_field_hash.merge!(compute_aws_vm_fields) if compute_aws_vm_ci_type?
        level_field_hash.merge!(compute_vmware_vcenter_vm_fields) if compute_vmware_vcenter_vm_ci_type?
        level_field_hash.merge!(compute_host_fields) if compute_host_ci_type?
        level_field_hash.merge!(compute_vmware_vcenter_host_fields) if compute_vmware_vcenter_host_ci_type?
        level_field_hash.merge!(vmware_fields) if vmware_server_ci_type? && item["virtual_machines"].present?
        level_field_hash
      end

      def hardware_fields
        hardware_field_values = { "last_audit_date_#{hardware_ci_type.id}" => get_audit_date(item["AuditInfo"]),
                                  "acquisition_date_#{hardware_ci_type.id}" => item["Device"]["acquisition_date"],
                                  "warranty_expiry_date_#{hardware_ci_type.id}" => item["Device"]["warranty_expiry_date"],
                                  "serial_number_#{hardware_ci_type.id}" => item["Device"]["serial_number"] }
        hardware_field_values["last_audit_date_#{hardware_ci_type.id}"] = item["Device"]["last_audit_time"] if item["Device"]["last_audit_time"].present?
        hardware_field_values["cost_#{hardware_ci_type.id}"] = item["Device"]["cost"] if item["Device"]["cost"].present?
        set_domain(hardware_field_values) if item["ComputerInfo"].present?
        hardware_field_values["asset_state_#{hardware_ci_type.id}"] = asset_state if asset_state
        hardware_field_values["product_#{hardware_ci_type.id}"] = @product.id if @product
        hardware_field_values.merge!(compute_type_fields) if compute_asset_type?
        hardware_field_values
      end

      def compute_asset_type?
        compute_azure_vm_ci_type? || compute_aws_vm_ci_type? || compute_vmware_vcenter_vm_ci_type? || compute_vmware_vcenter_host_ci_type?
      end

      def compute_type_fields
        fields = {}
        fields["compute_type_#{hardware_ci_type.id}"] = 'Virtual'
        fields["virtual_subtype_#{hardware_ci_type.id}"] = VIRTUAL_SUBTYPES[provider] if provider.present?
        fields
      end

      def set_domain(hardware_field_values)
        fqdn, nbios = item["ComputerInfo"]["fqdnDomain"], item["ComputerInfo"]["netbiosDomain"]
        record = (account.domains.find_or_create_by(name: fqdn) if fqdn.present?) || (account.domains.find_or_create_by(name: nbios) if nbios.present?)
        hardware_field_values["domain_#{hardware_ci_type.id}"] = record.id if record
      end

      def add_new_os_name_choice
        begin
          os_name = item["OperatingSystem"]["os"] if item["OperatingSystem"].present?
          os_field_obj = @account.ci_type_fields.includes(:picklist_values).find_by(name: "os_#{computer_ci_type.id}")
          os_field_obj.picklist_values.create!(value: os_name) if(os_name.present? and !known_os?(os_field_obj, os_name))
        rescue => e
          Rails.logger.error "Exception in adding as name choice #{e.message} : #{e.backtrace}"
        end
      end

      def known_os?(os_name_field, os_name)
        Sharding.run_on_replica do
          os_name_field.picklist_values.where(value: os_name).present?
        end
      end

      def set_level_value_from_component(component)
        process_cpu_info(component) if component["processor"].present?
        process_disk_space(component) if component["logical_drive"].present?
        @mac_address = (component["interface"]&.first && component["interface"][0]["mac_address"].presence) || (component["network_adapter"]&.first && component["network_adapter"][0]["mac_address"].presence)
      end

      def process_cpu_info(component)
        @cpu_speed = component["processor"][0]["cpu_speed"]
        @no_of_cores = 0
        component["processor"].each { |processor| @no_of_cores += processor["no_of_cores"].to_i }
      end

      def process_disk_space(component)
        @disk_space = 0.0
        component["logical_drive"].each { |drive| @disk_space += drive["capacity"].to_f if drive["drive_type"].eql?("Local") }
      end

      def computer_fields
        computer_field_values = item["OperatingSystem"].blank? ? {} : { "os_#{computer_ci_type.id}" => item["OperatingSystem"]["os"], "os_version_#{computer_ci_type.id}" => item["OperatingSystem"]["os_version"],
                                                                        "os_service_pack_#{computer_ci_type.id}" => item["OperatingSystem"]["os_service_pack"] }
        computer_field_values["uuid_#{computer_ci_type.id}"] = item["Device"]["uuid"]
        computer_field_values["hostname_#{computer_ci_type.id}"] = get_name(item)
        computer_field_values["mac_address_#{computer_ci_type.id}"] = mac_address if mac_address
        computer_field_values["mac_address_#{computer_ci_type.id}"] = item["Device"]["mac_address"] if item["Device"]["mac_address"].present?
        computer_field_values["cpu_core_count_#{computer_ci_type.id}"] = no_of_cores if no_of_cores
        computer_field_values["cpu_speed_#{computer_ci_type.id}"] = cpu_speed.gsub(/[a-zA-Z]+/, '').strip if cpu_speed
        computer_field_values["disk_space_#{computer_ci_type.id}"] = disk_space if disk_space
        computer_field_values["computer_ip_address_#{computer_ci_type.id}"] = device_info.ip_address
        computer_field_values["last_login_by_#{computer_ci_type.id}"] = item["user"].try(:[], "sAMAccountName")
        computer_field_values["memory_#{computer_ci_type.id}"] = item["ComputerInfo"]["total_physical_memory"].gsub(/[a-zA-Z]+/, '').strip if item["ComputerInfo"] &. []("total_physical_memory")
        computer_field_values.merge!(compute_fields_under_computer(item['CloudInfo'])) if cloud_info_present?(item['CloudInfo'])
        add_new_os_name_choice
        computer_field_values
      end

      def compute_fields_under_computer(cloud_info)
        fields = { "provider_type_#{computer_ci_type.id}" => cloud_provider,
                   "state_#{computer_ci_type.id}" => COMPUTE_STATE }
        fields["item_id_#{computer_ci_type.id}"] = cloud_info['instance_id'] if set_item_id?(cloud_info)
        fields
      end

      def compute_azure_vm_ci_type?
        ci_type.path_ids.include?(compute_azure_vm_ci_type.id)
      end

      def compute_aws_vm_ci_type?
        ci_type.path_ids.include?(compute_aws_vm_ci_type.id)
      end

      def compute_vmware_vcenter_vm_ci_type?
        ci_type.path_ids.include?(compute_vmware_vcenter_vm_ci_type.id)
      end

      def compute_host_ci_type?
        ci_type.path_ids.include?(compute_host_ci_type.id)
      end

      def compute_vmware_vcenter_host_ci_type?
        ci_type.path_ids.include?(compute_vmware_vcenter_host_ci_type.id)
      end

      def vmware_server_ci_type?
        ci_type.path_ids.include?(vmware_server_ci_type.id)
      end

      def set_last_updated_source
        @cloud_ci.last_updated_source = Cmdb::CmdbHelper::AUTHORS_LABEL.invert[RequestStore.store[:discovery_author]]
        @cloud_ci.last_updated_source_id = discovery_author.id
      end

      def set_identifier_hash_values
        @cloud_ci.is_identifier_hash_updated = true if @new_hierarchy # setting is_identifier_hash_updated true here to by-pass the model callback to set identifier hash
        return if item.key?("virtual_machines") || item["Device"]["serial_number"].blank? # not generating hash if sno is blank and for vmware host vms
        fields_values_for_hash = [ item["Device"]["serial_number"], device_info.mac_address, item["Device"]["uuid"]] # do not change order
        fields_values_for_hash << get_compute_cloud_instance_id if @new_hierarchy && get_compute_cloud_instance_id.present? # we are adding item_id before ref_id in config_item model callback. So following the same order here
        fields_values_for_hash << cloud_ci_type.ref_id
        @cloud_ci.identifier_hash = Asset::AssetMd5HashGenerator.call(fields_values_for_hash)
      end

      def get_compute_cloud_instance_id
        return nil if !compute_asset_type?
        return compute_cloud_instance_id if set_item_id?(item['CloudInfo'])
        @instance_id ||= find_compute_instance_id
      end

      def find_compute_instance_id
        cloud_ci.cmdb_ci_level_1_field&.read_attribute(Cmdb::CiLevel_1Field.compute_item_id_field)
      end

      def get_name(item)
        @device_name ||= item["Device"]["name"] && item["Device"]["name"].strip
      end

      def compute_aws_vm_fields
        return {} if compute_cloud_instance_id.blank?
        { "cd_instance_id_#{compute_aws_vm_ci_type.id}" => compute_cloud_instance_id }
      end

      def compute_azure_vm_fields
        { "computer_name_#{compute_azure_vm_ci_type.id}" => get_name(item) }
      end

      def compute_vmware_vcenter_vm_fields
        return {} if compute_cloud_instance_id.blank?
        {"bios_uuid_#{compute_vmware_vcenter_vm_ci_type.id}" => compute_cloud_instance_id}
      end

      def compute_vmware_vcenter_host_fields
        fields = {  "os_type_#{compute_vmware_vcenter_host_ci_type.id}" => item["OperatingSystem"].try(:[], "os"),
                    "connection_state_#{compute_vmware_vcenter_host_ci_type.id}" => "Connected"
        }
        fields["bios_uuid_#{compute_vmware_vcenter_host_ci_type.id}"] = compute_cloud_instance_id if compute_cloud_instance_id.present?
        fields
      end

      def compute_host_fields
        {
          "state_#{cloud_ci_type.id}" => HOST_STATE
        }
      end

      def vmware_fields
        vmware_fields_hash = { "logical_processors_#{vmware_server_ci_type.id}" => item["Device"]["logical_cpu"],
          "nic_count_#{vmware_server_ci_type.id}" => item["Device"]["nic_count"]
        }
        vmware_fields_hash
      end

      def cloud_provider
        provider_value = item.dig('CloudInfo', 'provider')
        DISCOVERY_SCANNED_CLOUD_PROVIDER_TO_PROVIDER_DROPDOWN_CHOICE.key?(provider_value) ? DISCOVERY_SCANNED_CLOUD_PROVIDER_TO_PROVIDER_DROPDOWN_CHOICE[provider_value] : provider_value
      end
    end
  end
end
