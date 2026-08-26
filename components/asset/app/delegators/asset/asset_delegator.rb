#frozen_string_literal: true
class Asset::AssetDelegator < BaseDelegator

	attr_reader :special_fields, :type_fields, :user_from_email, :agent_id, :group_id, :depreciation_id, :department_id_from_name, :user_id, :product_id_from_name, :ci_type

	validate :validate_user, if: -> { self[:user_id] || self[:user_email].present? }
	validate :validate_department_id, if: -> { self[:department_id] }
	validate :validate_department_name, if: -> { RequestStore.read(:channel_api) && key?(:department_name) }
	validate :validate_agent_id, if: -> { self[:agent_id] }
	validate :validate_group_id, if: -> { self[:group_id] }
	validate :resolve_channel_workspace_from_group, if: -> { channel_api? && self[:group_id].present? && @action.to_s == 'create' }
	validate :group_agent_mapping, if: -> { self[:agent_id] || self[:group_id] }
	validate :validate_workspace_id, if: -> { self[:workspace_id].present? }
	validate :workspace_group_mapping, if: -> { self[:group_id].present? && Account.current.multi_workspace_mode? }
	validate :workspace_agent_mapping, if: -> { self[:agent_id].present? && Account.current.multi_workspace_mode? }
	validate :validate_location_id, if: -> { self[:location_id] }
	validate :validate_depreciation_id, if: -> { self[:level_field_attributes] && self[:level_field_attributes][:depreciation_id] }
	validate :validate_product_id, if: -> { self[:level_field_attributes] && self[:level_field_attributes][@special_fields[:default_product]] }
	validate :validate_product, if: -> {  RequestStore.read(:channel_api) && self[:level_field_attributes] && self[:level_field_attributes].key?(:product) }
	validate :validate_vendor_id, if: -> { self[:level_field_attributes] && self[:level_field_attributes][@special_fields[:default_vendor]] }
	validate :validate_product_vendor, if: -> { self[:level_field_attributes] && (self[:level_field_attributes][@special_fields[:default_vendor]] || self[:level_field_attributes][@special_fields[:default_product]])  && errors[@special_fields[:default_product]].blank? && errors[@special_fields[:default_vendor]].blank? }
	validate :validate_asset_state, if: -> { self[:level_field_attributes] && self[:level_field_attributes][@special_fields[:default_asset_state]] }
	validate :validate_aws_account, if: -> { self[:level_field_attributes] && self[:level_field_attributes][@special_fields[:default_aws_account]] }
	validate :validate_aws_region, if: -> { self[:level_field_attributes] && self[:level_field_attributes][@special_fields[:default_aws_region]] }
	validate :validate_salvage_depreciation_required_fields, if: -> { self[:level_field_attributes] && ( self[:level_field_attributes][:depreciation_id] || self[:level_field_attributes][:salvage] ) && errors[:depreciation_id].blank? }
	validate :validate_salvage_cost, if: -> { self[:level_field_attributes] && self[:level_field_attributes][:salvage] && errors[:salvage].blank? && errors[@finance_fields[:default_cost]].blank?}
	validate :validate_warranty_acquisition, if: -> { self[:level_field_attributes] && (self[:level_field_attributes][@special_fields[:default_warranty_expiry_date]] || self[:level_field_attributes][@finance_fields[:default_acquisition_date]]) }

	def initialize(record, action, item)
		@current_account = Account.current
		@item = item
		@ci_type = Cmdb::CiType.find_by(id: record['ci_type_id']) || @item.ci_type
		@action = action
		@type_fields = @ci_type.path_field_objs
		@level_field_values = @item.level_field_values(Cmdb::CiType.level_fields_mapping(@ci_type.id)[@ci_type.id]) if @item
		#These fields are mapped to different models
		@finance_fields = {}
		@special_fields = @type_fields.each_with_object({}) do |field, hsh|
			singleton_class.send(:attr_accessor, field.name)
			hsh[field.field_type.to_sym] = field.name if Asset::AssetConstants::TYPE_FIELDS_TO_VALIDATE.include?(field.field_type)
			@finance_fields[field.field_type.to_sym] = field.name if Asset::AssetConstants::DEPRECIATION_SALVAGE_REQUIRED_FIELDS.include?(field.field_type)
		end
		super(record)
	end

	def validate_agent_id
			unless @current_account.users.exists?(id: self[:agent_id], helpdesk_agent: true)
				errors.add(:agent_id, :invalid_agent, agent: self[:agent_id])
			end
		end

		def validate_user
			if self[:user_id]
				@user = @current_account.users.find_by(id: self[:user_id])
				return if @user.present?
				errors.add(:user_id, :invalid_contact, id: self[:user_id])
			else
				@user_from_email = @current_account.users.select("users.id").joins(:user_emails).where("user_emails.email = ?", self[:user_email]).first
				return if RequestStore.read(:channel_api)
				unless @user_from_email.present?
					errors.add(:user_email, :invalid_contact_email, email: self[:user_email])
				end
			end
		end

		def validate_department_id
			unless @current_account.departments.exists?(id: self[:department_id])
				errors.add(:department_id, :invalid_department, department: self[:department_id])
			end
		end

		def validate_location_id
			unless @current_account.cmdb_locations.exists?(id: self[:location_id])
				errors.add(:location_id, :location, location: self[:location_id])
			end
		end

		def validate_group_id
			unless @current_account.groups.exists?(id: self[:group_id])
				errors.add(:group_id, :invalid_group, group: self[:group_id])
			end
		end

		def group_agent_mapping
      grp_id = self[:group_id] if key?(:group_id)
      agt_id = self[:agent_id] if key?(:agent_id)
      if grp_id && agt_id
        mapping_result = @current_account.agent_groups.where(user_id: agt_id, group_id: grp_id, observer: false).exists?
        errors.add(:agent_id, :"Assigned agent isn't a member of the group.", agent: agt_id) unless mapping_result
      elsif agt_id && @item&.group_id
        mapping_result = @current_account.agent_groups.where(user_id: agt_id, group_id: @item&.group_id, observer: false).exists?
        errors.add(:agent_id, :"Assigned agent isn't a member of the group.", agent: agt_id) unless mapping_result
      end
    end

		def workspace_agent_mapping
			return if errors[:agent_id].present?
			workspace_id = self.key?(:workspace_id) ? self[:workspace_id] : @item&.workspace_id
			agent_id = self.key?(:agent_id) ? self[:agent_id] : @item&.agent_id
			return unless workspace_id && agent_id
			return if @current_account.workspace_privileges.where(user_id: agent_id, workspace_id: workspace_id).exists?
			errors.add(:agent_id, :agent_workspace_mismatch, agent: agent_id, workspace: workspace_id)
		end

		# D42-46589: channel API only — resolve workspace_id from group when omitted/blank.
		def resolve_channel_workspace_from_group
			return if channel_workspace_id_provided?

			grp_workspace_id = @current_account.groups.where(id: self[:group_id]).pick(:workspace_id)
			self[:workspace_id] = grp_workspace_id if grp_workspace_id.present?
		end

		def workspace_group_mapping
			group_id = self[:group_id] || @item&.group_id
			return if group_id.nil? || errors[:group_id].present?
			workspace_id = self[:workspace_id] || @item&.workspace_id
			return if @current_account.groups.where(id: group_id, workspace_id: workspace_id).exists?
			errors.add(:group_id, :group_workspace_mismatch, group: self[:group_id], workspace: workspace_id)
		end

		def channel_api?
			RequestStore.read(:channel_api)
		end

		def channel_workspace_id_provided?
			key?(:workspace_id) && self[:workspace_id].present?
		end

		def validate_product_id
			unless @current_account.itil_products.exists?(id: self[:level_field_attributes][@special_fields[:default_product]])
				errors.add(@special_fields[:default_product], :invalid_product, product: self[:level_field_attributes][@special_fields[:default_product]])
			else
				unless @ci_type.get_product_list.exists?(id: self[:level_field_attributes][@special_fields[:default_product]])
					errors.add(@special_fields[:default_product], :invalid_product_ci_type, product: self[:level_field_attributes][@special_fields[:default_product]], ci_type: self[:ci_type_id])
				end
			end
		end

		def validate_product
			product_name = RailsFullSanitizer.sanitize(self[:level_field_attributes][:product][:name].strip)
			manufacturer_name = RailsFullSanitizer.sanitize(self[:level_field_attributes][:product][:manufacturer]&.strip)
			product_handler = Asset::ProductHandler.new
			@product_id_from_name = product_handler.find_product(product_name)&.id
			if @product_id_from_name.present?
				errors.add('product', :invalid_product_ci_type, product: @product_id_from_name, ci_type: @ci_type.id) unless @ci_type.get_product_list.exists?(id: @product_id_from_name)
			else
				@product_id_from_name = product_handler.create(product_name, manufacturer_name, @ci_type)&.id
			end
		end

		def validate_vendor_id
			unless @current_account.itil_vendors.exists?(id: self[:level_field_attributes][@special_fields[:default_vendor]])
				errors.add(@special_fields[:default_vendor], :invalid_vendor, vendor: self[:level_field_attributes][@special_fields[:default_vendor]])
			end
		end

		def validate_product_vendor
			product_id = @product_id_from_name || self[:level_field_attributes][@special_fields[:default_product]] || (@level_field_values && @level_field_values[@special_fields[:default_product]])
			vendor_id = self[:level_field_attributes][@special_fields[:default_vendor]] || (@level_field_values && @level_field_values[@special_fields[:default_vendor]])
			return if vendor_id.blank?
			unless @current_account.itil_product_vendors.exists?(product_id: product_id, vendor_id: vendor_id)
				errors.add(@special_fields[:default_vendor], :invalid_product_vendor, product: product_id,  vendor: vendor_id)
			end
		end

		def validate_aws_account
			unless @current_account.aws_accounts.exists?(id: self[:level_field_attributes][@special_fields[:default_aws_account]])
				errors.add(@special_fields[:default_aws_account], :invalid_aws_account, aws_account: self[:level_field_attributes][@special_fields[:default_aws_account]])
			end
		end

		def validate_aws_region
			unless Itil::AwsConstants::REGION_NAMES_BY_ID.keys.include?(self[:level_field_attributes][@special_fields[:default_aws_region]])
				errors.add(@special_fields[:default_aws_region], :invalid_aws_region, aws_region: self[:level_field_attributes][@special_fields[:default_aws_region]])
			end
		end

		def validate_depreciation_id
			unless @current_account.cmdb_depreciations.exists?(id: self[:level_field_attributes][:depreciation_id])
				errors.add(:depreciation_id, :invalid_depreciation, depreciation: self[:level_field_attributes][:depreciation_id])
			end
		end

		def validate_asset_state
			asset_state_value = self[:level_field_attributes][@special_fields[:default_asset_state]].strip
			# First check if exists by name
			return if @current_account.ci_asset_states.exists?(name: asset_state_value)
			# If not found by name, check if exists by id (only if value is an integer)
			if (Integer(asset_state_value) rescue nil)
				asset_state_record = @current_account.ci_asset_states.find_by(state_id: asset_state_value)
				if asset_state_record.present?
					# Update the value to use the name from the found record
					self[:level_field_attributes][@special_fields[:default_asset_state]] = asset_state_record.name
					return
				end
			end
			# If not found by name or id, add error
			errors.add(@special_fields[:default_asset_state], :invalid_asset_state, asset_state: asset_state_value)
		end

		def validate_salvage_depreciation_required_fields
			fields = {}
			fields[@finance_fields[:default_cost]] = self[:level_field_attributes][@finance_fields[:default_cost]] || (@level_field_values && @level_field_values[@finance_fields[:default_cost]])
			fields[:salvage] = self[:level_field_attributes][:salvage] || @item&.salvage
			fields[:depreciation_id] = self[:level_field_attributes][:depreciation_id] || @item&.depreciation_id
			fields[@finance_fields[:default_acquisition_date]] = self[:level_field_attributes][@finance_fields[:default_acquisition_date]] || (@level_field_values && @level_field_values[@finance_fields[:default_acquisition_date]])
			fields.each do |field_key, field_val|
				errors.add(field_key, :sal_dep_field_required) if field_val.blank?
			end
		end

		def cost_value
		  self[:level_field_attributes][@finance_fields[:default_cost]] || (@level_field_values && @level_field_values[@finance_fields[:default_cost]])
		end

		def validate_salvage_cost
			cost = cost_value
			salvage = self[:level_field_attributes][:salvage] || @item&.salvage
			return if cost.present? && cost > salvage
			errors.add(:salvage, :salvage_cost)
		end

		def validate_warranty_acquisition
			acqisition_date = self[:level_field_attributes][@finance_fields[:default_acquisition_date]] || (@level_field_values && @level_field_values[@finance_fields[:default_acquisition_date]]&.iso8601)
			warranty_expiry_date = self[:level_field_attributes][@special_fields[:default_warranty_expiry_date]] || (@level_field_values && @level_field_values[@special_fields[:default_warranty_expiry_date]]&.iso8601)
      errors.add(@special_fields[:default_warranty_expiry_date], :warranty_lt_acquistion) if warranty_expiry_date && acqisition_date && (Time.zone.parse(warranty_expiry_date).change(sec: 0) <= Time.zone.parse(acqisition_date).change(sec: 0)) # Warranty expiry should be greater than acquistion date to prevent UI auto-adjustment.
		end

  def validate_workspace_id
    active_workspace = Account.current.workspaces.where(state: Workspace::WORKSPACE_STATE[:active], display_id: self[:workspace_id]).exists?
    errors.add(:workspace_id, message: :inactive_workspace_id, module_name: 'Asset') unless active_workspace
  end

  def validate_department_name
    department_handler = Asset::DepartmentHandler.new
    asset_user = fetch_user
    if self[:department_name].present?
      @department_id_from_name = department_handler.find_department_by_name(self[:department_name])&.id
      @user_id = (@department_id_from_name.present? && asset_user.present? && !department_handler.department_user_mapping_exists?(@department_id_from_name, asset_user.id)) ? nil : asset_user&.id # set user as null only when department and user mapping does not exist
    elsif asset_user.present? # case: self[:department_name] is empty and user is available for asset -> set department from user (jamf discovery flow)
      @department_id_from_name = department_handler.fetch_department_from_user(asset_user, @item&.department_id)
      @user_id = asset_user.id
    end
  end

  def fetch_user
    if key?(:user_id)
      @user
    elsif key?(:user_email)
      @user_from_email
    else
      @item&.user
    end
  end
end
