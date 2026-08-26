# frozen_string_literal: true
module Asset
  module MarketplaceAppsDiscovery
    class AssetDataPreProcessor
      attr_reader :account, :payload, :ci_type, :ci_type_fields

      def initialize(args)
        @account = args[:account]
        @payload = args[:payload]
        @ci_type = args[:ci_type]
        @ci_type_fields = args[:ci_type_fields]
      end

      def perform
        preprocess_name
        preprocess_impact
        preprocess_description
        preprocess_location
        preprocess_department
        preprocess_agent
        preprocess_user
        preprocess_group
        preprocess_level_fields
        validate_mapping_fields
        payload
      end

      private

      def preprocess_name
        return if payload[:name].blank?
        name = RailsFullSanitizer.sanitize(payload[:name].strip)
        payload.delete(:name) and return if name.blank?
        payload[:name] = name
      end

      def preprocess_impact
        return if payload[:impact].blank?
        impact = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY.key(payload[:impact].downcase)
        payload.delete(:impact) and return if impact.blank?
        payload[:impact] = impact
      end

      def preprocess_description
        return if payload[:description].blank?
        description = RailsFullSanitizer.sanitize(payload[:description].strip)
        payload.delete(:description) and return if description.blank?
        payload[:description] = description
      end

      def preprocess_location
        return if payload[:location_id].blank?
        location = account.cmdb_locations.find_by(name: RailsFullSanitizer.sanitize(payload[:location_id].strip))
        payload.delete(:location_id) and return if location.blank?
        payload[:location_id] = location.id
      end

      def preprocess_department
        return if payload[:department_id].blank?
        department = account.departments.find_by(name: RailsFullSanitizer.sanitize(payload[:department_id].strip))
        payload.delete(:department_id) and return if department.blank?
        payload[:department_id] = department.id
      end

      def preprocess_agent
        return if payload[:agent_id].blank?
        agent = account.users.find_by(email: RailsFullSanitizer.sanitize(payload[:agent_id].strip), helpdesk_agent: true)
        payload.delete(:agent_id) and return if agent.blank?
        payload[:agent_id] = agent.id
      end

      def preprocess_user
        return if payload[:user_id].blank?
        user = account.users.find_by(email: RailsFullSanitizer.sanitize(payload[:user_id].strip))
        payload.delete(:user_id) and return if user.blank?
        payload[:user_id] = user.id
      end

      def preprocess_group
        return if payload[:group_id].blank?
        group = account.groups.find_by(name: RailsFullSanitizer.sanitize(payload[:group_id].strip))
        payload.delete(:group_id) and return if group.blank?
        payload[:group_id] = group.id
      end

      def preprocess_level_fields
        preprocess_product
        preprocess_vendor
        preprocess_domain
        preprocess_asset_state
        preprocess_serial_number
        preprocess_depreciation
        preprocess_memory
        preprocess_cpu_speed
        preprocess_disk_space
      end

      def preprocess_product
        return if payload[:level_field_attributes][@ci_type_fields[:default_product]].blank?
        product_name = RailsFullSanitizer.sanitize(payload[:level_field_attributes][@ci_type_fields[:default_product]].strip)
        product = account.itil_products.find_by(name: product_name)
        payload[:level_field_attributes].delete(@ci_type_fields[:default_product]) and return if product.blank?
        payload[:level_field_attributes][@ci_type_fields[:default_product]] = product.id
        payload[:level_field_attributes][:product_name] = product_name
      end

      def preprocess_vendor
        return if payload[:level_field_attributes][@ci_type_fields[:default_vendor]].blank?
        vendor = account.itil_vendors.find_by(name: RailsFullSanitizer.sanitize(payload[:level_field_attributes][@ci_type_fields[:default_vendor]].strip))
        payload[:level_field_attributes].delete(@ci_type_fields[:default_vendor]) and return if vendor.blank?
        payload[:level_field_attributes][@ci_type_fields[:default_vendor]] = vendor.id
      end

      def preprocess_domain
        return if payload[:level_field_attributes][@ci_type_fields[:default_domain]].blank?
        domain = RailsFullSanitizer.sanitize(payload[:level_field_attributes][@ci_type_fields[:default_domain]].strip)
        payload[:level_field_attributes].delete(@ci_type_fields[:default_domain]) and return if domain.blank?
        payload[:level_field_attributes][@ci_type_fields[:default_domain]] = account.domains.find_or_create_by(name: domain).id.to_s
      end

      def preprocess_asset_state
        return if payload[:level_field_attributes][@ci_type_fields[:default_asset_state]].blank?
        asset_state = account.ci_asset_states.find_by(name: RailsFullSanitizer.sanitize(payload[:level_field_attributes][@ci_type_fields[:default_asset_state]].strip))
        payload[:level_field_attributes].delete(@ci_type_fields[:default_asset_state]) and return if asset_state.blank?
        payload[:level_field_attributes][@ci_type_fields[:default_asset_state]] = asset_state.name
      end

      def preprocess_serial_number
        return if payload[:level_field_attributes][@ci_type_fields[:default_serial_number]].blank?
        serial_number = RailsFullSanitizer.sanitize(payload[:level_field_attributes][@ci_type_fields[:default_serial_number]].strip)
        payload[:level_field_attributes].delete(@ci_type_fields[:default_serial_number]) and return if serial_number.blank?
        payload[:level_field_attributes][@ci_type_fields[:default_serial_number]] = serial_number
      end

      def preprocess_depreciation
        return if payload[:level_field_attributes][:depreciation_id].blank?
        depreciation = account.cmdb_depreciations.find_by(name: payload[:level_field_attributes][:depreciation_id])
        payload[:level_field_attributes].delete(:depreciation_id) and return if depreciation.blank?
        payload[:level_field_attributes][:depreciation_id] = depreciation.id
      end

      def preprocess_memory
        return if payload[:level_field_attributes][@ci_type_fields[:default_memory]].blank?
        default_memory = size_converter(payload[:level_field_attributes][@ci_type_fields[:default_memory]].to_i, :giga)
        payload[:level_field_attributes][@ci_type_fields[:default_memory]] = default_memory
      end

      def preprocess_cpu_speed
        return if payload[:level_field_attributes][@ci_type_fields[:default_cpu_speed]].blank?
        default_cpu_speed = size_converter(payload[:level_field_attributes][@ci_type_fields[:default_cpu_speed]].to_i, :giga)
        payload[:level_field_attributes][@ci_type_fields[:default_cpu_speed]] = default_cpu_speed
      end

      def preprocess_disk_space
        return if payload[:level_field_attributes][@ci_type_fields[:default_disk_space]].blank?
        default_disk_space = size_converter(payload[:level_field_attributes][@ci_type_fields[:default_disk_space]].to_i, :giga)
        payload[:level_field_attributes][@ci_type_fields[:default_disk_space]] = default_disk_space
      end

      def size_converter(size, kind)
        c = { kilo: 1, mega: 2, giga: 3, tera: 4 }[kind]
        (size.to_f / 2**(10 * c)).to_i
      end

      def validate_mapping_fields
        check_valid_agent
        check_valid_group
        check_group_agent_mapping
        check_product_vendor_mapping
        check_salvage_cost
        check_warranty_acquisition
      end

      def check_valid_agent
        return if payload[:agent_id].blank?
        payload.delete(:agent_id) and return unless account.workspace_privileges.where(user_id: payload[:agent_id], workspace_id:  Workspace.primary_workspace.id).exists?
      end

      def check_valid_group
        return if payload[:group_id].blank?
        payload.delete(:group_id) and return unless account.groups.where(id: payload[:group_id], workspace_id: Workspace.primary_workspace.id).exists?
      end

      def check_group_agent_mapping
        return unless payload[:group_id].present? && payload[:agent_id].present?
        payload.delete(:group_id) and return unless account.agent_groups.where(user_id: payload[:agent_id], group_id: payload[:group_id], observer: false).exists?
      end

      def check_product_vendor_mapping
        return unless payload[:level_field_attributes][@ci_type_fields[:default_product]].present? && payload[:level_field_attributes][@ci_type_fields[:default_vendor]].present?
        payload[:level_field_attributes].delete(@ci_type_fields[:default_vendor]) and return unless account.itil_product_vendors.exists?(product_id:  payload[:level_field_attributes][@ci_type_fields[:default_product]], vendor_id:  payload[:level_field_attributes][@ci_type_fields[:default_vendor]])
      end

      def check_salvage_cost
        return unless payload[:level_field_attributes][@ci_type_fields[:default_cost]].present? && payload[:level_field_attributes][@ci_type_fields[:salvage]].present?
        payload[:level_field_attributes].delete(@ci_type_fields[:salvage]) and return unless payload[:level_field_attributes][@ci_type_fields[:default_cost]] > payload[:level_field_attributes][@ci_type_fields[:salvage]]
      end

      def check_warranty_acquisition
        return unless payload[:level_field_attributes][@ci_type_fields[:default_acquisition_date]].present? && payload[:level_field_attributes][@ci_type_fields[:default_warranty_expiry_date]].present?
        payload[:level_field_attributes].delete(@ci_type_fields[:default_warranty_expiry_date]) and return unless payload[:level_field_attributes][@ci_type_fields[:default_warranty_expiry_date]] < payload[:level_field_attributes][@ci_type_fields[:default_acquisition_date]]
      end
    end
  end
end
