class Cmdb::Client::HardwareCiService

	include Cmdb::CmdbConstants
	include Cmdb::CmdbHelper
	include Cmdb::Client::SerialNumberHandler
	include Cmdb::Client::DiscoveryErrors
	include Cmdb::Discovery::DiscoveryHelper

	attr_reader :account, :client, :manufacturer_name, :ci_type, :computer_ci_type, :hardware_ci_type,
	:mobile_ci_type , :tablet_ci_type , :server_ci_type, :other_devices_ci_type, :computer_subtree_ids, :asset_state,
	:is_snmp, :mac_address, :cpu_speed, :no_of_cores, :disk_space, :snmp_ci_type, :scan_agent, :snmp_device

	attr_accessor :item

	def initialize(current_account, client_data_hash, current_client,sc_agent=nil,chrome_os_client=nil, jamf_client=nil)
		@account = current_account
		@client = current_client
		@item = client_data_hash
		@scan_agent =  sc_agent
		@chrome_os_client = chrome_os_client
		@jamf_client = jamf_client
		@snmp_device = check_for_oid
    @mac_machine = mac_machine?
		set_device_type
	end	

	def add_hardware_ci (ci_id=nil)
		build_ci_to_update ci_id
		set_manufacturer_name
		if @account.features_included?(:discovery_auto_assignment) || @jamf_client || @chrome_os_client
			set_user
			set_department
		end
		set_snmp_data
		set_location
		set_level_value_from_component @item["Components"] if @item["Components"].present?
		@ci.level_field_attributes = set_fields
		set_updated_by
		if @ci.save!
			create_components if @item["Components"].present?
			create_virtual_machines if @item["virtual_machines"].present?
		end
		@ci
	end

	private

		def set_updated_by
			@ci.last_updated_source = Cmdb::CmdbHelper::AUTHORS_LABEL.invert[RequestStore.store[:discovery_author]]
			@ci.last_updated_source_id = client ? client.id : scan_agent ? scan_agent.id : nil
		end

		def set_device_type
			device_type = item['Device']['type'].downcase.gsub(/\s/, '_').strip
			init_ci_types device_type
			@manufacturer_name = item["Device"]["manufacturer"] && item["Device"]["manufacturer"].strip
      model_name = (
        if mac_model_identifier_present?
          enhanced_mac_model_name || get_model_name
        else
          get_model_name
        end)
			assign_product_and_ci_type(model_name) if model_name.present?
			raise Cmdb::Client::DiscoveryErrors::CiTypeIdentificationError, "The model #{model_name} is associated with a ci type #{@ci_type} that is not hardware, so could not update through discovery" unless @ci_type.is_hardware?
			@is_snmp = @ci_type.is_snmp?
		end

    def mac_model_identifier_present?
      @mac_machine && @account.features_included?(:itam_mac_model_identifier) && item['Device']['model_identifier'].present?
    end

		def check_for_oid
			# checking for presence of oid to identify other custom SNMP ci type other than the traditional 5 SNMP Types
			item['system'].try(:[], 'oid').present? || item['Device'].try(:[], 'oid').present?
		end

    def mac_machine?
      return false if (scan_agent || client).blank?
      if scan_agent.present?
        scan_agent.os_type.eql?(Itil::ScanAgent::OS_TYPES[:mac])
      else
        item['Device']['manufacturer']&.eql?('Apple Inc.')
      end
    end

    def enhanced_mac_model_name
      Cmdb::Discovery::Configuration.find_by(key: item['Device']['model_identifier'], entry_type: Cmdb::Discovery::Configuration::TYPE[:mac_model_identifier]).value
    end

    def get_model_name
      item['Device']['model'] && item['Device']['model'].strip
    end

		def assign_product_and_ci_type(model_name)
		  @product = account.itil_products.find_by(name: model_name)
		  if @product && @ci_type.subtree_ids.include?(@product.ci_type_id)
		    @ci_type = @product.ci_type
		  elsif @product.blank?
		    @ci_type.enable_ancestors if @ci_type.disabled
		    @product = @ci_type.products.create(name: model_name, manufacturer: manufacturer_name )
		  end
		end

		def set_manufacturer_name
			if(!@product.blank? && !manufacturer_name.blank? && !@product.manufacturer.eql?(manufacturer_name))
				((@product.manufacturer = manufacturer_name) && @product.save!) 
			end
		end

		def set_fields
			level_field_hash = {}
			level_field_hash.merge!(hardware_fields)
			level_field_hash.merge!(computer_fields) if @ci_type.path_ids.include?(computer_ci_type.id)
			level_field_hash.merge!(snmp_fields) if(@is_snmp)
			level_field_hash.merge!(mobile_fields) if @jamf_client && (@ci_type.path_ids & [mobile_ci_type.id, tablet_ci_type.id]).any?
			level_field_hash.merge!(vmware_fields) if @item["virtual_machines"].present?
			level_field_hash.merge!(custom_fields) # TO-DO: Remove the custom_fields call here after sending the data through "type_fields" key in device json for SCCM.
			level_field_hash.merge!(type_fields) if @snmp_device # since we will be sending type pields in device hash only for snmp devices
			level_field_hash
		end

		def hardware_fields
			hardware_field_values = { "last_audit_date_#{hardware_ci_type.id}" => get_audit_date(item["AuditInfo"]),
									"acquisition_date_#{hardware_ci_type.id}" => item["Device"]["acquisition_date"],
									"warranty_expiry_date_#{hardware_ci_type.id}" => item["Device"]["warranty_expiry_date"],
									"serial_number_#{hardware_ci_type.id}" => item["Device"]["serial_number"] }
			hardware_field_values["last_audit_date_#{hardware_ci_type.id}"] = item["Device"]["last_audit_time"] unless item["Device"]["last_audit_time"].blank?
			hardware_field_values["cost_#{hardware_ci_type.id}"] = item["Device"]["cost"] unless item["Device"]["cost"].blank?
			unless item["ComputerInfo"].blank?
				fqdn, nbios = item["ComputerInfo"]["fqdnDomain"], item["ComputerInfo"]["netbiosDomain"]
				record = (account.domains.find_or_create_by(name: fqdn) if fqdn.present?) || (account.domains.find_or_create_by(name: nbios) if nbios.present?)
				hardware_field_values["domain_#{hardware_ci_type.id}"] = record.id if record
			end
			hardware_field_values["asset_state_#{hardware_ci_type.id}"] = asset_state if asset_state
			hardware_field_values["product_#{hardware_ci_type.id}"] = @product.id if @product
			hardware_field_values
		end

		def computer_fields
			computer_field_values = item["OperatingSystem"].blank? ? {} : { "os_#{computer_ci_type.id}" => item["OperatingSystem"]["os"], "os_version_#{computer_ci_type.id}" => item["OperatingSystem"]["os_version"], 
																																		"os_service_pack_#{computer_ci_type.id}" => item["OperatingSystem"]["os_service_pack"] } 
			computer_field_values["uuid_#{computer_ci_type.id}"] = item["Device"]["uuid"]
			computer_field_values["hostname_#{computer_ci_type.id}"] = get_name(item)
			computer_field_values["mac_address_#{computer_ci_type.id}"] = self.mac_address if self.mac_address
			computer_field_values["mac_address_#{computer_ci_type.id}"] = item["Device"]["mac_address"] unless item["Device"]["mac_address"].blank?
			computer_field_values["cpu_core_count_#{computer_ci_type.id}"] = self.no_of_cores if self.no_of_cores
			computer_field_values["cpu_speed_#{computer_ci_type.id}"] = cpu_speed.gsub(/[a-zA-Z]+/, '').strip if cpu_speed
			computer_field_values["disk_space_#{computer_ci_type.id}"] = self.disk_space if self.disk_space
			computer_field_values["computer_ip_address_#{computer_ci_type.id}"] = Cmdb::Client::DeviceInfoProvider.new(item).ip_address
			computer_field_values["last_login_by_#{computer_ci_type.id}"] = item["user"].try(:[], "sAMAccountName")
			computer_field_values["memory_#{computer_ci_type.id}"] = item["ComputerInfo"]["total_physical_memory"].gsub(/[a-zA-Z]+/, '').strip if item["ComputerInfo"] &. []("total_physical_memory")
			if @jamf_client && item["ComputerInfo"] 
				computer_field_values["cpu_core_count_#{computer_ci_type.id}"] = item["ComputerInfo"]["no_of_cores"]
				computer_field_values["cpu_speed_#{computer_ci_type.id}"] = item["ComputerInfo"]["cpu_speed"]
				computer_field_values["disk_space_#{computer_ci_type.id}"] = item["ComputerInfo"]["disk_space"]
				computer_field_values["computer_ip_address_#{computer_ci_type.id}"] = item["ComputerInfo"]["ip_address"]
			elsif @chrome_os_client && item["ComputerInfo"]
				computer_field_values["memory_#{computer_ci_type.id}"] = item["ComputerInfo"]["memory"]
				computer_field_values["disk_space_#{computer_ci_type.id}"] = item["ComputerInfo"]["disk_space"]
				computer_field_values["last_login_by_#{computer_ci_type.id}"] = item["ComputerInfo"]["last_login_by"]
			end
			computer_field_values["item_id_#{computer_ci_type.id}"] = item['CloudInfo']['instance_id'] if set_item_id?(item['CloudInfo'])
			begin
				os_name = item["OperatingSystem"]["os"] unless item["OperatingSystem"].blank?
				os_field_obj = @account.ci_type_fields.includes(:picklist_values).find_by(name: "os_#{computer_ci_type.id}")
				add_new_os_name_choice(os_field_obj, os_name) if(!os_name.blank? and !known_os?(os_field_obj, os_name))
			rescue Exception => e
				NewRelic::Agent.notice_error(e)
			end
			computer_field_values
		end

		def mobile_fields
			ci_type_id = @ci_type.path_ids.include?(tablet_ci_type.id) ? tablet_ci_type.id : mobile_ci_type.id
			mobile_field_values = item["OperatingSystem"].blank? ? {} : { "os_#{ci_type_id}" => item["OperatingSystem"]["os"], "os_version_#{ci_type_id}" => item["OperatingSystem"]["os_version"] } 
			unless item['Mobile'].blank?
				mobile_field_values["memory_#{ci_type_id}"] = item['Mobile']['total_physical_memory']
				mobile_field_values["imei_number_#{ci_type_id}"] = item['Mobile']['imei'] if @ci_type.path_ids.include?(mobile_ci_type.id)
			end
			mobile_field_values
		end

		def snmp_fields
			snmp_field_values = {}
			snmp_field_values["system_oid_#{@ci_type.id}"] = item["system"].try(:[], "oid") if(@ci_type.ref_id == Cmdb::CmdbConstants::CI_TYPES[:snmp])
			snmp_field_values["mac_address_#{@ci_type.id}"] = item['Components']['interface'].find { |interface|  !interface['mac_address'].blank? && valid_mac_address_format?(interface['mac_address']) }.try(:[], 'mac_address') if item['Components'].try(:[], 'interface')
			snmp_field_values["ip_address_#{@ci_type.id}"] = item['Device']['ip_address'] if item['Device']['ip_address'].present?
			snmp_field_values["firmware_#{@ci_type.id}"] = item['system'].try(:[], 'firmware_name')
			snmp_field_values["firmware_version_#{@ci_type.id}"] = item['system'].try(:[], 'firmware_version')
			snmp_field_values
		end

		%w(custom_fields type_fields).each do |fields|
			query = (fields == 'custom_fields') ? ("field_type LIKE 'custom_%' AND label IN (?) AND ci_type_id IN (?)") : ("label IN (?) AND ci_type_id IN (?)")
			define_method(fields) do
				return {} if @item.dig("AdditionalInfo", fields).blank?
				value_hash = {}
				f_labels = @item["AdditionalInfo"][fields].keys
				Cmdb::CiTypeField.where(query, f_labels, @ci_type.path_ids).includes(:picklist_values).order("ci_type_id, position").each do |cf|
					if valid_cf?(cf, @item["AdditionalInfo"][fields][cf.label])
						value_hash[cf.name] = parse_data(cf, @item["AdditionalInfo"][fields][cf.label])
					end
				end
				value_hash
			end
		end

		def valid_cf?(field, value)
			return true if (value.blank? && field.col_type != "checkbox") # Blank value should nullify the existing. Checkbox is an exception to avoid nullyfing default 0 value.
			begin
				case(field.col_type)
					when "text"
						value.to_s.length <= MAX_LENGTH_STRING
					when "paragraph"
						true
					when "bigint"
						# Referred ActiveRecord::Type::Integer.max_value.
						Integer(value) && (MIN_BIGINT_VAL...MAX_BIGINT_VAL).cover?(value.to_i)
					when "integer"
						Integer(value) && (MIN_INT_VAL..MAX_INT_VAL).cover?(value.to_i)
					when "number"
						Float(value) && (MIN_DECIMAL_VAL..MAX_DECIMAL_VAL).cover?(value.to_f)
					when "checkbox"
						[TrueClass, FalseClass].include?(value.class)
					when "date"
						parse_date_in_utc(value).is_a?(DateTime)
					when "dropdown"
						# Only dropdown field. Nested is not supported for now
						field.dom_type == "dropdown" ? (field.choices.map(&:last).include?(value.to_s)) : false
					else
						false
				end
			rescue => e
				false
			end
		end

		def parse_data(field, value)
			case(field.col_type)
				when "date"
					parse_date_in_utc(value)
				when "checkbox"
					# Assinging false will store NULL in db due to a check in Asset::CiLevelFields.set_levelfield_value (nil if blank?)
					# To avoid storing third state (i.e, NULL) for boolean, simply storing 1 OR 0
					value ? 1 : 0
				else
					value
			end
		end

		def parse_date_in_utc(date_value)
			return "" if date_value.blank?
			DateTime.strptime(date_value, Cmdb::ConfigItem::DATE_FORMAT_FOR_RESQUE[1])
		end

		def known_os?(os_name_field, os_name)
			Sharding.run_on_replica do
				os_name_field.picklist_values.any? { |entry| entry.value.casecmp(os_name) == 0 }
			end
		end

		def add_new_os_name_choice(os_name_field, os_name)
			os_name_field.picklist_values.create!(:value => os_name)
		end

		def create_components
			components_to_save = @item["Components"]
			components_by_type = @ci.cmdb_components.blank? ? {} : @ci.cmdb_components.each_with_object({}) { |c,o| o[c.component_type]=c } 
			components_to_save.each do |c_key, c_value|
				begin
					c_type = Cmdb::Component::COMP_CONFIG[c_key.to_sym].try(:[], :id)
					if c_type && c_value.present?
						component = (components_by_type[c_type] || @ci.cmdb_components.build(component_type: c_type))
						component.data_set_attr, component.from_discovery = c_value, true
						component.save! if component.changed?
					end
				rescue => e
					NewRelic::Agent.notice_error(e)
				end
			end
		end

		def create_virtual_machines
			begin
				vms = @item["virtual_machines"]
				virtual_machines = @ci.cmdb_virtual_machine || @ci.build_cmdb_virtual_machine
				virtual_machines.data_set_attr = vms
				puts ">>> #{virtual_machines.data_set_attr.class}"
				virtual_machines.save!
			rescue => e
				NewRelic::Agent.notice_error(e)
			end
		end

		def get_name(item)
			@device_name ||= item["Device"]["name"] && item["Device"]["name"].strip
		end

		def vmware_fields
			ci_type_id = @ci.ci_type.id
			vmware_fields_hash = {	"logical_processors_#{ci_type_id}" => item["Device"]["logical_cpu"], 
								"nic_count_#{ci_type_id}" => item["Device"]["nic_count"]
							}
			vmware_fields_hash
		end

		def set_user
			if item['Device']['user'].present? && (@chrome_os_client || @ci.user.nil? || jamf_overwrite_fields?)# ChromeConnector and jamf uses item['Device']['user']
				user = account.users.find_by(email: item['Device']['user'])
				@ci.user = user if user
			else
				user_key = item['owner'].present? ? 'owner' : 'user' # probe - sccm devices uses owner hash for used by logic.
				user = nil
				if user_key == 'owner' && item[user_key]['sAMAccountName'] =~ AccountConstants::EMAIL_VALIDATOR
					user = account.users.find_by(email: item[user_key]['sAMAccountName'])
				elsif item[user_key].try(:[],'sAMAccountName').present? && (item[user_key]['fqdnDomain'].present? || item[user_key]['netbiosDomain'].present?) #Probe and scan agent use item['user']
					domain_names = [item[user_key]['fqdnDomain'], item[user_key]['netbiosDomain']].reject { |d_name| d_name.blank? }
					user = account.ad_users.where(["itil_ad_users.login_name = ? AND itil_domains.name in (?) AND itil_ad_users.`admin` = ?",item[user_key]['sAMAccountName'], domain_names, false]).
					joins(:itil_domain, :user).where("users.deleted = ? AND users.blocked = ?", false, false).order("updated_at DESC").first.try(:user)
				end
				@ci.user = user if user
			end
		end
		
		def init_ci_types(device_type)
			asset_types_object = Cmdb::CiType.ci_types_by_ref_id_cache
			@ci_type = asset_types_object[CI_TYPES[device_type.downcase.gsub(" ","_").to_sym]] || asset_types_object[CI_TYPES[:computer]]
			['hardware','computer','server','other_devices','snmp','mobile', 'tablet'].each {|type_name| instance_variable_set("@#{type_name}_ci_type",asset_types_object[CI_TYPES[type_name.to_sym]]) }
		end

		def build_ci_to_update(ci_id=nil)
			name = get_name(item)
			unless ci_id
				raise ComputeAssetCreateError.new('Ignoring the asset payload as instance id is absent but cloud info present') if !@client&.sccm? && !item_id_present?(item['CloudInfo']) && cloud_vm?(item)
				@ci_type.enable_ancestors if @ci_type.disabled
				@ci = @ci_type.config_items.build(:name => name)
				@ci.description = item['Device']['description'] if item['Device']['description'].present?
				@asset_state = IN_USE
				set_author
			else
				@ci = Cmdb::ConfigItem.find(ci_id)
        if overwrite_asset_name?(account.id, @ci, name)
          @ci.name = name
          update_alias_name = true
        end
				if @ci.ci_type.is_uncertain_ci_type? && !@ci_type.is_uncertain_ci_type?
					@ci_type.enable_ancestors if @ci_type.disabled
					@ci.ci_type = @ci_type
				end
				@ci_type = @ci.ci_type
				@is_snmp = @ci_type.is_snmp?
				@ci.description = item['Device']['description'] if item['Device']['description'].present? && @ci.description.blank?
			end
			@asset_state = map_chrome_status if item['Device']['status'].present?
			@ci.asset_tag = item['Device']['asset_tag'] if item['Device']['asset_tag'].present?
			@ci.from_discovery = true
			@ci.assigned_on_date, @ci.assigned_on_time = Date.today, Time.zone.now.beginning_of_minute unless @ci.assigned_on
			@ci.alias_name = "#{name}_#{account.id}" if @ci.alias_name.blank? || update_alias_name # during create alias_name will be empty
			@ci.location_id = client.location_id if client && @ci.location_id.blank?		
			item['Device']['serial_number'] = nil if snmp_device && @ci.serial_number.present?
		end

    def set_author
			client_obj = scan_agent || client
      if client_obj
        @ci.author_id = client_obj.id
        @ci.author_type = Cmdb::CmdbHelper::AUTHORS_LABEL.invert[RequestStore.store[:discovery_author]]
      elsif @chrome_os_client
        @ci.author = @chrome_os_client
      else
        @ci.author_type = Cmdb::CmdbHelper::JAMF_AUTHOR
      end
    end

		def set_department
			if (@ci.department_id.blank? || jamf_overwrite_fields?) && @item['department'].present?
				@ci.department_id = @jamf_client ? process_department_with_user_validation : find_department_id(@item['department'].strip)
			elsif @ci.user_id.present? && @item['department'].blank?
				@ci.department_id = fetch_department_from_user(@ci.user, @ci.department_id)
			end
		end

		def process_department_with_user_validation
			department_id = find_department_id(@item['department'].strip)
			if @ci.user_id.present? && department_id.present?
				user_department_ids = @ci.user.departments&.ids || []
				@ci.department_id = (user_department_ids.include?(department_id) ? department_id : nil)
			else
				@ci.department_id = department_id
			end
		end

		def find_department_id(department_name)
			Itil::Department.select("id").where(["name=?", department_name]).first.try(:id)
		end

		def set_location
			if @ci.location_id.blank? && @item['Device']['location'].present?
				@ci.location_id = account.cmdb_locations.select("id").where(["name = ?",item["Device"]["location"]]).first.try(:id)
			end
		end

		def map_chrome_status
				case @item['Device']['status']
					when "ACTIVE", "DELINQUENT"
						IN_USE
					when "DEPROVISIONED", "DISABLED" 
						RETIRED
					when "INACTIVE"
						IN_STOCK
					when "RETURN_ARRIVED", "RETURN_REQUESTED", "SHIPPED"
						IN_TRANSIT
					when "UNKNOWN"
						MISSING
				end
		end


		def set_snmp_data
			if @is_snmp && !item["system"].blank?
				@ci.description = item["system"]["description"]
				ci_location = check_for_one(account.cmdb_locations.select("id").where(["name = ?",item["system"]["location"]]).to_a)
				@ci.location_id = ci_location.id if((!item["system"]["location"].blank?) && (!ci_location.blank?))
			end
		end

		def set_level_value_from_component component
			if component["processor"].present?
				@cpu_speed = component["processor"][0]["cpu_speed"]
				@no_of_cores = 0
				component["processor"].each { |processor| @no_of_cores+=processor["no_of_cores"].to_i}
			end
			if component["logical_drive"].present?
				@disk_space = 0.0
				component["logical_drive"].each {|drive| @disk_space+=drive["capacity"].to_f if drive["drive_type"].eql?("Local")}
			end
			@mac_address = (component["interface"]&.first && component["interface"][0]["mac_address"].presence) || (component["network_adapter"]&.first && component["network_adapter"][0]["mac_address"].presence)
		end

		def jamf_overwrite_fields?
			@jamf_client && @jamf_client.overwrite_user?
		end
end
