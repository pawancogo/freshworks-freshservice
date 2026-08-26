# frozen_string_literal: true

class UserFieldGroupsController < ApiApplicationController
  before_action :validate_default_field_groups_changes, only: [:update, :destroy]

  PERMITTED_PARAMS = [:label, :visibility, :view_access_role_ids, :edit_access_role_ids].freeze

  def index
    super
    render_view(UserFieldGroupBlueprint, @items, :ok, { view: :private_api, root: :user_field_groups })
  end

  def show
    render_view(UserFieldGroupBlueprint, @item, :ok, { view: :private_api, root: :user_field_group })
  end

  def create
    render_custom_errors(@item) and return unless @item.save
    render_view(UserFieldGroupBlueprint, @item, :created, { view: :private_api, root: :user_field_group })
  end

  def update
    super
    render_view(UserFieldGroupBlueprint, @item, :ok, { view: :private_api, root: :user_field_group }) unless errors_present?
  end

  private

  def scoper
    Account.current.user_field_groups.includes(:view_access_roles, :edit_access_roles)
  end

  def validate_params
    params[cname] = params[cname].permit(*PERMITTED_PARAMS)
    validator = UserFieldGroupsValidation.new(params[cname], params[:action])
    render_custom_errors(validator, true) and return unless validator.valid?
    delegator = UserFieldGroupDelegator.new(params[cname], @item)
    render_custom_errors(delegator, true) unless delegator.valid?
  end

  def validate_default_field_groups_changes
    return unless @item.default?
    @item.errors.add(:base, I18n.t('js_translations.user_field_group.validation.default_field_group_changes_not_permitted'))
    render_custom_errors(@item)
  end

  def errors_present?
    @errors or @error
  end

  def sanitize_params
    params[cname][:view_access_role_ids] = unique_role_ids(:view_access_role_ids)
    params[cname][:edit_access_role_ids] = unique_role_ids(:edit_access_role_ids)
  end

  def unique_role_ids(role_ids_key)
    params[cname][role_ids_key].uniq if params[cname][role_ids_key]
  end
end
