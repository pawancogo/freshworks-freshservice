# frozen_string_literal: true

class UserFieldGroupDelegator < BaseDelegator
  validate :roles

  def initialize(request_params, item)
    @request_params = request_params
    @item = item
    super(item)
  end

  private

  def roles
    validate_roles(:view_access_role_ids) if @request_params[:view_access_role_ids]
    validate_roles(:edit_access_role_ids) if @request_params[:edit_access_role_ids]
  end

  def validate_roles(role_ids_key)
    role_ids = @request_params[role_ids_key]
    invalid_role_ids = role_ids - Account.current.admin_role_ids

    return if invalid_role_ids.blank?

    errors.add(role_ids_key, I18n.t('js_translations.user_field_group.validation.invalid_role'))
    (@error_options ||= {}).deep_merge!(
      role_ids_key => { invalid_role_ids: invalid_role_ids.join(', ') }
    )
  end
end
