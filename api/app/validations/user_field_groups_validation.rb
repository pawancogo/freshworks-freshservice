# frozen_string_literal: true

class UserFieldGroupsValidation < ApiValidation
  attr_accessor :label, :visibility, :view_access_role_ids, :edit_access_role_ids

  validates :label, required: true, data_type: { rules: String }, custom_length: { minimum: 1, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  validates :visibility, required: true, data_type: { rules: Integer }, custom_inclusion: { in: UserFieldGroup::visibilities.values }
  validates :view_access_role_ids, data_type: { rules: Array, allow_blank: true, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :edit_access_role_ids, data_type: { rules: Array, allow_blank: true, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validate :all_admins_visibility_and_roles
  validate :user_field_groups_limit

  def initialize(request_params, action)
    @request_params = request_params
    @action = action
    super(request_params)
  end

  private

  def user_field_groups_limit
    errors.add(:base, I18n.t('js_translations.user_field_group.validation.max_limit',  limit: UserFieldGroup::FIELD_GROUPS_LIMIT )) if @action.eql?('create') && Account.current.user_field_groups_from_cache.count + 1 > UserFieldGroup::FIELD_GROUPS_LIMIT
  end

  def all_admins_visibility_and_roles
    validate_all_admins_visibility_and_roles(:view_access_role_ids) if @request_params[:view_access_role_ids]
    validate_all_admins_visibility_and_roles(:edit_access_role_ids) if @request_params[:edit_access_role_ids]
  end

  def validate_all_admins_visibility_and_roles(role_ids_key)
    errors.add(role_ids_key, I18n.t('js_translations.user_field_group.validation.roles_not_permitted')) if @request_params[:visibility] == UserFieldGroup::visibilities[:all_admins] && @request_params[role_ids_key].present?
  end
end
