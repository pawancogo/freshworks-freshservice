#frozen_string_literal: true
class Software::ApplicationDelegator < BaseDelegator
  attr_accessor :user_id, :manufacturer_id

	validate :validate_manufacturer_id, if: -> { self[:manufacturer_id] }
	validate :validate_user_id, if: -> { self[:user_id] }
  validate :validate_custom_fields, if: -> { self[:custom_field] && self[:custom_field].keys.length > 0 }
  validate :validate_ws_id, if: -> { self[:workspace_id] && @action.to_sym.eql?(:update) }
  validate :workspace_visibility, if: -> { self[:workspace_id] }
  validate :workspace_access

	def initialize(record, item, action, channel_api)
		@current_account = Account.current
		@item = item
		@action = action
    @channel_api = channel_api
		super(record)
	end

  def validate_manufacturer_id
		unless @current_account.itil_vendors.exists?(id: self[:manufacturer_id])
			errors.add(:manufacturer_id, :invalid_manufacturer_id, invalid_manufacturer_id: self[:manufacturer_id])
		end
	end

	def validate_user_id
		unless @current_account.users.exists?(id: self[:user_id])
			errors.add(:user_id, :invalid_prime_user_id, invalid_prime_user_id: self[:user_id])
		end
	end

  def validate_custom_fields
    invalid_fields = invalid_cf_names
    return unless invalid_fields.present?
    errors.add(:custom_field, :invalid_custom_field, invalid_custom_field: invalid_fields)
  end

  def workspace_visibility
  	return if errors[:workspace_id].present?
    errors.add(:workspace_id, :invalid_workspace) unless Workspace.find_by(display_id: self[:workspace_id])&.visible?
  end

  def workspace_access
    return if @channel_api || errors[:workspace_id].present?
    errors.add(:access_denied, :access_denied) unless check_ws_privilege(self[:workspace_id].presence)
  end

  def check_ws_privilege(ws_id)
    User.current.privilege?(:manage_ci, nil, options: { workspace_id: ws_id })
  end

  def validate_ws_id
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: 'Software')) unless @item.workspace_id == self[:workspace_id]
  end

  private

  def invalid_cf_names
    self[:custom_field].keys - @current_account.cmdb_application_form.custom_field_names
  end
end
