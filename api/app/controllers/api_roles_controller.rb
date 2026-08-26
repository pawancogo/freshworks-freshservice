# frozen_string_literal: true
class ApiRolesController < ApiApplicationController
  include GlobalOnlyModuleValidationConcern
  include StrongParams::Role
  CLEAN_PARAMS_MAPPING = { privileges: :privilege_list }

  before_action :validate_active_users, only: [:destroy], if: -> { Current.private_api? }
  before_action :validate_name_uniqueness, :sanitize_privileges, :add_report_privileges, only: [:create, :update], if: -> { Current.private_api? }
  before_action :validate_custom_role, only: [:update, :destroy], if: -> { Current.private_api? }
  before_action :validate_migration_status, only: [:create, :update, :destroy]
  before_action :delegator_validation, only: :update

  def create
    create_role_service = RoleCreateService.new({role_params: params[cname].merge(default: false)})
    role = create_role_service.call
    if role
      render_blueprint(role, { view: :api_v2_show_private, root: :role }, 201, send(:admin_role_url, role.id))
    else
      role ||= create_role_service.role
      render_custom_errors(role)
    end
  end

  def update
    update_role_service = RoleUpdateService.new({role_params: params[cname], role_obj: @item})
    @item = update_role_service.call
    if @item
      render_blueprint(@item, { view: :api_v2_show_private, root: :role })
    else
      @item ||= update_role_service.role
      render_custom_errors(@item)
    end
  end

  def index
    super
    view_name = private_api? ? :api_v2_index_private : :public_api
    render_options = {view: view_name, user_count: Role.role_count_hash, root: 'roles'}
    render_options[:meta] = build_meta_data(scoper)
    @json_response = RoleBlueprint.render(@items, render_options)
    render '/json_response'
  end

  def build_meta_data(scoper)
    meta = {}
    meta = {used_co_pilot_count: Account.current.used_co_pilot_count, co_pilot_lic_count: Account.current.co_pilot_lic_count} if Account.current.freddy_copilot_addon?
    if Account.current.er_granular_rbac?
      total_agent_roles = scoper.where(role_type: Role::ROLE_TYPES[:data]).count
      total_admin_roles = scoper.where(role_type: Role::ROLE_TYPES[:admin]).count
      meta.merge!({
        total_agent_roles: total_agent_roles,
        total_admin_roles: total_admin_roles,
        total_count: @total_count,
        page: params[:page] || ApiSearchConstants::DEFAULT_PAGE,
        per_page: params[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE,
        order_by: params[:order_by],
        order_type: params[:order_type] || ApiSearchConstants::NAME_COLUMN,
        q: params[:q],
        role_type: params[:role_type]
      })
    end
    meta
  end

  def agents
    load_object
    ids = @item.user_roles.exclude_archived_ws.map(&:user_id).uniq
    users = paginate_items( @item.users.where(deleted: false, id: ids))
    render_options = { root: :users, view: :support }
    if Account.current.er_granular_rbac?
      render_options[:meta] = {
        total_count: @item.users.where(deleted: false).count,
        page: params[:page] || ApiSearchConstants::DEFAULT_PAGE,
        per_page: params[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE
      }
    end
    @json_response = UserBlueprint.render(users, render_options)
    render '/json_response'
  end

  def show
    super
    view_name = private_api? ? :api_v2_show_private : :public_api
    render_view(RoleBlueprint, @item, :ok, {view: view_name, root: :role})
  end

  def clone
    load_object
    new_item = @item.dup
    if @item.default?
      default_role_label = @item.name.parameterize.underscore
      new_item.name = I18n.t("roles.default_roles.#{default_role_label}")
      new_item.description = I18n.t("roles.default_roles.#{default_role_label + '_description'}")
    end
    new_item.name = "#{I18n.t('dispatch.copy_of')} #{new_item.name}"
    render_blueprint(new_item, { view: :api_v2_show_private, root: :role })
  end

  def destroy
    delete_role_service = RoleDeleteService.new({role_obj: @item})
    @item = delete_role_service.call
    if @item
      head :no_content
    else
      @item ||= delete_role_service.role
      render_custom_errors(@item)
    end
  end

  def validate_params
    ParamsHelper.assign_and_clean_params(CLEAN_PARAMS_MAPPING, params[cname])
    role_validator = RoleValidation.new(params[cname], @item, { action: action })
    render_custom_errors(role_validator, true) unless role_validator.valid?
  end

  private

  def admin_module
    true
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index, :agents].include?(action)
    return permissible_workspace_ids.present?
  end

  def allowed_to_access?
    super
  end

  def validate_filter_params
    super(%w[role_type q order_by order_type])
  end

  def validate_name_uniqueness
    return unless params[cname][:name]
    return unless scoper.where(name: params[cname][:name]).exists?
    @item.errors.add(:name, I18n.t('flash.roles.name_exists'))
    render_custom_errors(@item)
  end

  def validate_migration_status
    return true unless BaseRedis.get_key(Redis::RedisKeys::WORKSPACE_MIGRATION_STATUS % {account_id: Account.current.id})
    @item.errors.add(:name, I18n.t('common.something_went_wrong'))
    render_custom_errors(@item)
  end

  def sanitize_privileges
    return unless params[cname][:privilege_list]
    role_type = params[cname][:role_type] || @item&.role_type
    allowed_privileges = []
    case role_type
      when Role::ROLE_TYPES[:admin]
        allowed_privileges = Helpdesk::Roles::ESM_ADMIN_PRIVILEGES
      when Role::ROLE_TYPES[:data]
        allowed_privileges = Helpdesk::Roles::ESM_DATA_ACCESS_PRIVILEGES
    end
    params[cname][:privilege_list] = params[cname][:privilege_list] & allowed_privileges
  end

  def add_report_privileges
    return if (params[cname][:privilege_list] & Helpdesk::Roles::REPORT_PRIVILEGES_NAMES).blank?
    # for ESM enabled accounts we do not show this privilege in the UI.
    # This is added implicitly when any anlytics privilege is selected
    params[cname][:privilege_list] << 'view_itil_advanced_reports'
  end

  def render_blueprint(data, options = {}, status = 200, location = nil)
    @json_response = RoleBlueprint.render(data, options)
    render '/json_response', status: status, location: location
  end

  def validate_custom_role
    return unless @item.default?

    head :forbidden
  end

  def validate_active_users
    return unless @item.users.where(deleted: false).exists?
    @item.errors.add(:destroy, I18n.t('flash.roles.delete.not_allowed'))
    render_custom_errors(@item)
  end

    def set_time_zone
      Time.zone = ApiConstants::UTC
    end

    def load_objects
      @items = if Account.current.er_granular_rbac?
        role_type_present = params[:role_type].present?
        roles = scoper
        if role_type_present
          role_type = (params[:role_type] == 'admin') ? Role::ROLE_TYPES[:admin] : Role::ROLE_TYPES[:data]
          roles = scoper.where(role_type: role_type)
        end
        roles = roles.where('name LIKE ?', "%#{params[:q]}%") if params[:q].present?
        roles = roles.reorder(order_params) if params[:order_by].present?
        @total_count = roles.count
        super(roles)
      else
        super(scoper)
      end
    end

    def order_params
      { params[:order_by] => params[:order_type] || 'name' }
    end

    def scoper
      current_account.roles.where.not(role_type: Role::ROLE_TYPES[:admin_and_data])
    end

    def load_object
      @item = scoper.detect { |role| role.id == params[:id].to_i }
      log_and_render_404 unless @item
    end

    # Roles page is not shown for sprout, blosssom and garden plans are based on this feature check
    def feature_name
      :custom_roles
    end

    def delegator_validation
      delegator = RoleDelegator.new(@item, params[cname])
      render_custom_errors(delegator, true) unless delegator.valid?
    end
end
