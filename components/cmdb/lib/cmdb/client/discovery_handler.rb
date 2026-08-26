class Cmdb::Client::DiscoveryHandler

	include Cmdb::Client::SerialNumberHandler
	include Cmdb::Client::DiscoveryErrors
	include Cmdb::CmdbHelper
	include Cmdb::Discovery::Constants
  include Cmdb::Client::SnmpAssetUpdateValidator
	
  attr_reader :account, :agent_scan, :update_using_name, :device_name, :device_sno, :ci_type, :computer_ci_type, :mobile_ci_type, :tablet_ci_type, :other_devices_ci_type, :item, :ci_id, :client, :sccm, :is_snmp, :other_snmp_ci_type, :snmp_sub_tree_ids, :sc_agent, :sc_associated_asset, :last_audit_update, :is_cloud_discovery, :is_virtual_machine, :cloud_asset, :cloud_asset_id

  def initialize(args)
    @account = args[:current_account]
    @client = args[:probe]
    @sc_agent = args[:scan_agent]
    @ci_id = sc_agent&.config_item_id
    @sc_associated_asset = Cmdb::ConfigItem.find(@ci_id) rescue nil if @ci_id.present?
    @agent_scan = args[:is_agent_discovery] || false
    discovery_data = args[:discovery_data]
    @device_sno = discovery_data['Device']['serial_number'] = filter_serial_number(discovery_data["Device"]["serial_number"] && discovery_data["Device"]["serial_number"].strip)
    @device_name = discovery_data['Device']['name']
    @item = discovery_data
    @sccm = args[:sccm_request] || false
    @last_audit_update = args[:asset_audit_request] || false
    @chrome_os_client = args[:chrome_connector_discovery]
    @jamf_client = args[:jamf_discovery]
    @is_cloud_discovery = args[:is_cloud_discovery] || false
    @device_info_provider = Cmdb::Client::DeviceInfoProvider.new(@item)
    cloud_provider_identifier = Cmdb::Client::CloudProviderIdentifier.new(item_data: discovery_data, serial_number: @device_sno)
    @is_virtual_machine = cloud_provider_identifier.provider.present? || cloud_provider_identifier.virtual_machine?
    @cloud_asset_id = args[:cloud_asset_id]
    @process_sw = args[:process_sw]
  end
	
	def process_data
    is_cloud_discovery ? cloud_asset_discovery : hardware_asset_discovery
	end

	private

    def hardware_asset_discovery
      Rails.logger.info("Processing via hardware asset discovery - asset name: #{device_name}, sno: #{device_sno}, account: #{account.id}")
      hardware_ci = Cmdb::Client::HardwareCiService.new(account, item, client, sc_agent, @chrome_os_client, @jamf_client)
      init_ci_types hardware_ci
      ci_id_by_agent
      ci_id_by_mac_sno
      ci_id_by_skip_match_ip_feature
      match_by_name if ci_id.nil? && ( @ci_type.ref_id == Cmdb::CmdbConstants::CI_TYPES[:snmp] || (@chrome_os_client.nil? && @jamf_client.nil?) )
      return if discovery_disabled?
      if last_audit_update
        Rails.logger.info("Asset Audit triggerred for non existing asset with name #{device_name} and sno #{device_sno} for the account - #{account.id}") && return if ci_id.blank?
        audit_asset
        # TO-DO: Send back response to Probe to retry/re-sync the asset and move the logic from worker to controller action to achieve retry flow
      else
        Rails.logger.info("Asset Sync triggerred with older data for asset with name #{device_name} and sno #{device_sno} for the account - #{account.id}") && return if ci_id.present? && @client && !check_for_latest_data(@item)
        ci = process_discovery_data(hardware_ci)
      end
      ci
    end

  def cloud_asset_discovery
    Rails.logger.info("Processing via cloud asset discovery - asset name: #{device_name}, sno: #{device_sno}, account: #{account.id}")
    asset_id = sc_agent ? sc_associated_asset&.id : cloud_asset_id
    discovery_author = sc_agent || client
    Cmdb::Client::CloudCiService.new({ current_account: account, client_data_hash: item, discovery_author: discovery_author, ci_id: asset_id, process_sw: @process_sw }).call
  end

    def check_for_latest_data(item)
      ci = Cmdb::ConfigItem.find(ci_id)
      return true if (ci.api_asset_sources & ['Jamf Connector', 'Chrome Connector']).present?
      current_audit_date = ci.cmdb_ci_level_0_field&.send('datetime_ci_03')
      payload_audit_date = get_audit_date(item["AuditInfo"])
      return true if current_audit_date.blank? || payload_audit_date.blank?
      current_audit_date <= payload_audit_date
    end

    def discovery_disabled?
      return false unless ci_id
      ci = Cmdb::ConfigItem.find(ci_id)
      discovery_disabled = !ci.is_discovery_enabled? && ci.managed_by_native_sources?
      Rails.logger.info("Discovery Disabled for the asset with id - #{ci_id} for the account - #{@account.id}") if discovery_disabled
      discovery_disabled
    end

    def ci_id_by_agent
      return unless ci_id
      # Checking and setting ci_id here again to see if the ci is deleted
      set_ci_id(Cmdb::ConfigItem.find(ci_id))
      # To avoid serial number duplication in case of update asset using agent single_access_token
      # no need to check serial number availability and update because if it is blank, it should be done by user or it is invalid
      remove_serial_number
    end

    def ci_id_by_mac_sno
      set_ci_id_by_mac if ci_id.nil? && is_snmp
      set_ci_id_for_jamf if @jamf_client
      asset_by_sno if ci_id.nil? && device_sno.present? && @jamf_client.nil? && !@snmp_device
    end

    def ci_id_by_skip_match_ip_feature
      set_ci_id_by_ip_address if is_snmp && ci_id.nil? && !account.features_included?(:snmp_discovery_skip_match_ip)
    end

    def process_discovery_data(hardware_ci_ins)
      hardware_ci_ins.item = item
      asset = hardware_ci_ins.add_hardware_ci(ci_id)
      process_software_info(asset)
      asset
    end

    def process_software_info(asset)
      computer_and_has_softwares = asset.ci_type.path_ids.include?(@computer_ci_type.id) && item.key?('Softwares')
      Cmdb::Discovery::InstalledApplicationsUpsert.call(asset, item, true) if computer_and_has_softwares && allow_software_discovery?(@account, non_linux_machine?(@device_info_provider.os_name, sc_agent&.os_type))
    end

    def audit_asset
      last_audit_date = get_audit_date(item["AuditInfo"])
      (Rails.logger.info("Invalid Audit Info - Skipping Asset Audit") && return) if last_audit_date.blank?
      begin
        config_item = Cmdb::ConfigItem.find(ci_id)
        config_item.level_field_attributes = { "last_audit_date_#{Cmdb::CiType.hardware.id}": last_audit_date }.with_indifferent_access
        config_item.from_discovery = true
        config_item.last_updated_source = @client.sccm? ? Cmdb::CmdbHelper::SCCM_PROBE_AUTHOR : @client.class.to_s
        config_item.last_updated_source_id = @client.id
        config_item.save!
      rescue => e
        Rails.logger.info("Exception occurred while auditing the asset - #{e}")
      end
    end

    def init_ci_types(hardware_ci_ins)
		  @ci_type = hardware_ci_ins.ci_type
		  @computer_ci_type = hardware_ci_ins.computer_ci_type
		  @mobile_ci_type = hardware_ci_ins.mobile_ci_type
		  @tablet_ci_type = hardware_ci_ins.tablet_ci_type
		  @other_devices_ci_type = hardware_ci_ins.other_devices_ci_type
		  @other_snmp_ci_type = hardware_ci_ins.snmp_ci_type
      @is_snmp = hardware_ci_ins.is_snmp
      @snmp_device = hardware_ci_ins.snmp_device
		end

		def active_asset_creation?(ci)
			!ci.disabled #no need of deleted condition because discovery won't set deleted column
		end

		def asset_update?
			ci_id.present?
		end

		def set_ci_id_for_jamf
			cis = find_cis_by_sno
			unless cis.blank?
				cis.length == 1 ? set_ci_id(cis.first) : (raise CiIdentificationError.new("There are more than one ci with the serial_no as #{device_sno} and the name as #{device_name}."))
			end
		end

    def match_by_name
      if is_snmp && !valid_display_name?(device_name)
        raise CiIdentificationError.new('The SNMP payload is not having a valid identifier') if fetch_mac_address.blank? # both mac address and name are invalid
        Rails.logger.info "The SNMP payload is not having a valid name: #{ device_name }"
      else
        asset_by_name
      end
    end

    def asset_by_sno
      # Reconciling probe and agent discovery
      sno_matched_assets = find_cis_by_sno
      filtered_assets = filter_cis(sno_matched_assets) if sno_matched_assets.present?
      return if !ci_id.nil? || filtered_assets.blank?
      assets_by_sno_name = filter_cis(filtered_assets, { column: 'name', value: device_name })
      filter_cis(assets_by_sno_name, { column: 'ci_type_id', value: ci_type.id }) if ci_id.nil? && !update_using_name # filter by ci type
      return if !ci_id.nil? || update_using_name
      raise CiIdentificationError.new("There are more than one ci with the serial_no as #{device_sno} and the name as #{device_name}.")
    end

    def asset_by_name
      # Reconciling probe and agent discovery
      filtered_assets = find_cis_by_name
      if filtered_assets.length > 1
        set_ci_id_by_ci_type(filtered_assets)
      elsif filtered_assets.length == 1 && !asset_update_conflict?(filtered_assets.first)
        unlink_config_item(filtered_assets.first.id) if agent_scan
        set_ci_id(filtered_assets.first)
      end
    end

    def set_ci_id_by_ci_type(cis_to_filter)
      if is_snmp
        asset = find_snmp_by_type(cis_to_filter)
        set_ci_id(asset) if asset.present?
        return
      else
        asset = assets_by_ci_type(cis_to_filter)
        if asset.present? && !asset_update_conflict?(asset)
          unlink_config_item(asset.id) if agent_scan
          set_ci_id(asset)
          return
        end
      end
      raise CiIdentificationError.new("There are more than one cis with the name #{device_name}.") if device_sno.blank?
    end

    def assets_by_ci_type(cis_to_filter)
      cis_p1, cis_p2, cis_p3 = [], [], [], []
      cis_to_filter.each do |config_item|
        case(config_item.ci_type_id)
          when ci_type.id; cis_p1 << config_item
          when other_devices_ci_type.id; cis_p2 << config_item
          else
            cis_p3 << config_item if(computer_ci_type.subtree_ids.include?(config_item.ci_type_id))
        end
      end
      cis = [cis_p1, cis_p2, cis_p3].detect { |assets| assets.present? }
      cis.first if cis.length == 1
    end

		def set_ci_id_by_mac
      mac_address = last_audit_update ? item['Device']['mac_address']&.find { |addr| valid_mac_address?(addr) } : fetch_mac_address
			ci = check_for_one(find_cis_by_mac(mac_address)) if mac_address.present?
			set_ci_id(ci) if ci
		end

    def fetch_mac_address
      interfaces = item['Components'].try(:[], 'interface')
      interfaces.find { |interface|  valid_mac_address?(interface['mac_address']) }.try(:[], 'mac_address') if interfaces.present?
    end

    def set_ci_id_by_ip_address
      cis_by_ip_field = find_cis_by_ip_address(item['Device']['ip_address']) unless item['Device']['ip_address'].blank? || @ci_type.ref_id == Cmdb::CmdbConstants::CI_TYPES[:snmp]
      ci = find_snmp_ci(cis_by_ip_field)
      if ci.nil?
        Rails.logger.info("Searching assets with IP as name")
        cis = find_cis_by_name_with_ip_address(item['Device']['ip_address'])
        ci = find_snmp_ci(cis)
      end
      set_ci_id(ci) if ci.present? && !asset_update_conflict?(ci)
    end

    def find_snmp_ci(cis)
      return unless cis.present?
      return cis.first if cis.length == 1
      find_snmp_by_type(cis)
    end

    def find_snmp_by_type(cis)
      cis_p1, cis_p2, cis_p3, cis_p4 = [], [], [], []
      cis.each do |config_item|
        case(config_item.ci_type_id)
          when ci_type.id; cis_p1 << config_item
          when other_snmp_ci_type.id; cis_p2 << config_item
          when other_devices_ci_type.id; cis_p3 << config_item
          else
            cis_p4 << config_item if(snmp_sub_tree_ids.include?(config_item.ci_type_id))
        end
      end
      (cis = cis_p1).blank? && (cis = cis_p2).blank? && (cis = cis_p3).blank? && (cis = cis_p4).blank?
      return cis.first if cis.length == 1
      find_ci_using_secondary_mac(cis)
    end

    def find_ci_using_secondary_mac(cis)
      cis.find { |ci| ci unless asset_update_conflict?(ci) }
    end

		def filter_cis(config_items, filter={})
			unless filter.blank?
				config_items = config_items.select {|config_item| config_item.send(filter[:column]) == filter[:value]}	
			end
			if(config_items.blank?)
				remove_serial_number
				@update_using_name = true
			elsif config_items.length == 1
        # NOTE: SNMP asset conflict check is not added, since this block is invoked for serial number match and for scan agent discovery
        config_item = config_items.first
        unlink_config_item(config_item.id) if @agent_scan && config_item.has_discovery_agent
				set_ci_id(config_item)
			end
			config_items
		end

    def unlink_config_item(config_item_id)
      Itil::ScanAgent.where(config_item_id: config_item_id).update_all(config_item_id: nil)
    end

    def remove_serial_number
      return if is_virtual_machine
      # to avoid serial number duplication, while updating asset using name or agent single_access_token
      item['Device']['serial_number'] = nil
    end

    def asset_update_conflict?(matched_asset)
      asset_serial_number = matched_asset.levelfield_values["serial_number_#{Cmdb::CiType.hardware.id}"]
      is_snmp ? snmp_asset_update_conflict?({ matched_asset: matched_asset, asset_serial_number: asset_serial_number, discovery_payload: item }) : serial_no_conflict?(asset_serial_number)
    end

		def set_ci_id(config_item)
			raise TrashedCiUpdateError.new("Could not update trashed ci through discovery.") if config_item.deleted
      raise TrashedCiUpdateError.new("Could not update archived ci through discovery.") if account.archived_ws_ids_from_cache.include?(config_item.workspace_id)
      @ci_id = config_item.id
		end

    def serial_no_conflict?(ci_serial_no)
      Rails.logger.info "Virtual machine - overwriting serial number for asset #{device_name} for the account: #{account.id}" and return false if is_virtual_machine
      # when discovery updates a ci by name, it should not update the ci which has valid serial no
      is_conflict = !(ci_serial_no.blank? || @device_sno.blank?)
      is_conflict = (ci_serial_no != @device_sno) if is_conflict && is_snmp # since SNMP assets are not matched by serial number
      is_conflict
    end

		def find_cis_by_sno
			cis = account.config_items.select("cmdb_config_items.id as `id`,cmdb_config_items.ci_type_id as `ci_type_id`, cmdb_config_items.name as `name`, cmdb_config_items.deleted as `deleted`, cmdb_config_items.disabled as `disabled`, cmdb_ci_level_0_fields.string_ci_02 as `ci_serial_no`, cmdb_config_items.workspace_id as `workspace_id`").				joins("inner join cmdb_ci_level_0_fields on cmdb_config_items.id=cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id=cmdb_ci_level_0_fields.account_id").
				where(["cmdb_config_items.roots_ref_id=? and cmdb_ci_level_0_fields.string_ci_02=?",Cmdb::CmdbConstants::CI_TYPES[:hardware],device_sno])
      cis
		end

		def find_cis_by_name
			if is_snmp
				type_ids = snmp_subtree_ci_type_ids
				type_ids << other_devices_ci_type.id << other_snmp_ci_type.id
			else
				type_ids = computer_ci_type.subtree_ids << ci_type.id << other_devices_ci_type.id
			end
      cis = account.config_items.select("cmdb_config_items.id as `id`,cmdb_config_items.ci_type_id as `ci_type_id`, cmdb_config_items.name as `name`, cmdb_config_items.deleted as `deleted`, cmdb_config_items.disabled as `disabled`, cmdb_ci_level_0_fields.string_ci_02 as `ci_serial_no`, cmdb_config_items.workspace_id as `workspace_id`").				joins("left join cmdb_ci_level_0_fields on cmdb_config_items.id=cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id=cmdb_ci_level_0_fields.account_id").
				where(["cmdb_config_items.ci_type_id in (?) and cmdb_config_items.name=?",type_ids,device_name])
			cis_with_agent_details(cis)
		end

    def snmp_subtree_ci_type_ids
      return @snmp_sub_tree_ids if @snmp_sub_tree_ids.present?
      ref_id_condition_array = (Cmdb::CiType::SNMP_CI_TYPES_REF_IDS - [Cmdb::CmdbConstants::CI_TYPES[:snmp]]).each_with_object([]) { |ref_id, array| array << "(ref_id BETWEEN #{ref_id} AND #{Cmdb::CiType.max_ref_id(ref_id)})" }
      @snmp_sub_tree_ids = account.ci_types.select("id").where(ref_id_condition_array.join(' OR ')).collect(&:id)
    end

		def find_cis_by_mac mac_address
			#Components table is queried with Like condition to find CI with particular mac address in interface.
			#Used this query, since the basic assumption is, number of SNMP devices scanned through Probe will be negligible. 
			#Need to change the approach, if there is any impact on performance.
			account.config_items.joins("INNER JOIN `cmdb_components` ON cmdb_components.config_item_id = cmdb_config_items.id and cmdb_components.account_id = cmdb_config_items.account_id")
				.where(["cmdb_components.component_type = ? && cmdb_components.data_set LIKE ?", Asset::ComponentConstants::COMP_CONFIG[:interface][:id], "%#{mac_address}%"])
				
		end

    def find_cis_by_ip_address(ip_address)
      # Matching with ip_address field of printer, router, switch, access_point & firewall
      snmp_type_ids = snmp_subtree_ci_type_ids.dup
      printer_type_id = account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
      snmp_type_ids.delete(printer_type_id)
      account.config_items.joins(:cmdb_ci_level_1_field)
        .where(['( cmdb_config_items.ci_type_id = :printer_type_id AND cmdb_ci_level_1_fields.string_ci_02 = :ip_address) OR ( cmdb_config_items.ci_type_id in (:snmp_type_ids) AND cmdb_ci_level_1_fields.string_ci_03 = :ip_address )', printer_type_id: printer_type_id, ip_address: ip_address, snmp_type_ids: snmp_type_ids])
    end

    def find_cis_by_name_with_ip_address(ip_address)
      return unless ip_address.present?
      type_ids = snmp_subtree_ci_type_ids
      type_ids << other_devices_ci_type.id << other_snmp_ci_type.id
      account.config_items.where(['ci_type_id in (?) AND name = ?', type_ids, ip_address])
    end

		def cis_with_agent_details(cis)
			unless cis.blank?
				ci_ids = cis.map(&:id)
				agent_ci_ids = Itil::ScanAgent.select("config_item_id").where(["config_item_id in (?)",ci_ids]).map(&:config_item_id)
				cis.each {|ci| ci.has_discovery_agent = agent_ci_ids.include?(ci.id)}
			end
		end

  def mac_machine?
    return @sc_agent.os_type == Itil::ScanAgent::OS_TYPES[:mac] if @sc_agent
  end
end
