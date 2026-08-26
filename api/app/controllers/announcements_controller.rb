# frozen_string_literal: true

class AnnouncementsController < ApiApplicationController
  include DefaultLocaleConcern
  include AnnouncementConstants

  skip_before_action :load_object
  before_action_for_account :set_primary_workspace, only: [:index], mode: :itsm
  before_action :load_object, only: [:show, :update, :destroy, :mark_as_read]
  before_action :validate_workspace, only: [:update]

  # private_api is handled by decorator when ember_dashboard is disabled. Deprecate after Ember Dashboard GA.
  def index
    @read_announcements = BaseRedis.smembers(Redis::RedisKeys.multi_key(:read_announcement_ids, current_account.id, User.current.id))
    fetch_announcements
    return render_public_api_response :index unless private_api?
    render_private_index_response
  end

  # private_api is handled by decorator when ember_dashboard is disabled. Deprecate after Ember Dashboard GA.
  def show
    @marked_as_read = mark_announcement_as_read if @announcement.active?
    return render_public_api_response :show unless private_api?
    render_private_show_response
  end

  # private_api renders only status when ember_dashboard is disabled. Deprecate after Ember Dashboard GA.
  def create
    # Rendering is_read as true for create/update calls as the user creating/updating would've read the announcement.
    @marked_as_read = true
    if announcement_delegator.valid? && @announcement.save
      private_api? ? render_private_show_response : render_public_api_response(:create)
    else
      render_create_errors
    end
  end

  def mark_as_read
    render_data({success: mark_announcement_as_read})
  end

  def fetch_unread_announcements
    unread_announcements = current_account.unread_announcement_from_cache
    render_data({data: unread_announcements.as_json(unread_announcement_params)})
  end
  
  # private_api renders only status when ember_dashboard is disabled. Deprecate after Ember Dashboard GA.
  def update
    ActiveRecord::Base.transaction do
      @post = @announcement.first_post
      @post.attributes = params[:itil_announcement].delete('post') if params[:itil_announcement][:post].present?
      @announcement.attributes = params[:itil_announcement]
      @announcement.resend_email = private_api? ? params[:resend_email].present? : params[:itil_announcement][:send_email]
      # Rendering is_read as true for create/update calls as the user creating/updating would've read the announcement.
      @marked_as_read = true
      raise ActiveRecord::Rollback unless update_success?
      private_api? ? render_private_show_response : render_public_api_response(:update)
    end
    render_update_errors unless performed?
  end

  def destroy
    @announcement.destroy
    @status = I18n.t('announcement.deleted_message', :title => @announcement.title)
    head 204
  end

  private

  def validatable_workspace_id
    workspace_id = super
    WorkspaceStrategies::Helpers::Announcement.fetch('validatable_workspace_id', workspace_id)
  end

  def render_create_errors
    if announcement_delegator.errors.present?
      render_custom_errors(announcement_delegator, true)
    else
      render_custom_errors(@announcement, false)
    end
  end

  def update_success?
    announcement_delegator.valid? && @post.save && @announcement.save
  end

  def render_update_errors
    if announcement_delegator.errors.present?
      render_custom_errors(announcement_delegator, true)
    elsif @post.errors.present?
      render_custom_errors(@post, false)
    elsif @announcement.errors.present?
      render_custom_errors(@announcement, false)
    end
  end

  def announcement_delegator
    @_announcement_delegator ||= AnnouncementDelegator.new(params, @announcement)
  end

    def check_params # update without any params, is not allowed.
      render_request_error :missing_params, 400 if params.blank?
    end

    def scoper
      current_account.itil_announcements.esm_applicable
    end

    def cname
      :itil_announcement
    end

    def fetch_announcements
      topics = private_api? ? scoper : Account.current.itil_announcements.esm_applicable(params[:workspace_id])
      local_scoper = topics.preload({user: :avatar}, :first_post, :replied_by_user, :accessibles)
      @current_page = page.to_i
      state = params[:state].to_sym
      announcements = if state.eql?(:all)
        local_scoper.order(planned_start_date: :desc)
      elsif state.eql?(:unread)
        local_scoper.unread_active_announcements(@read_announcements)
      else
        local_scoper.send("#{params[:state]}_announcements")
      end
      @announcements = @items = (private_api? ? feature_fetch(announcements) : paginate_items(announcements))
    end

    def feature_fetch(announcements)
      announcements.paginate(page: page, per_page: per_page)
    end

    def load_object
      @announcement = @item = scoper.find(params[:id])
      log_and_render_404 unless @item
    end

    def validate_workspace
      edit_privilege = (@announcement.user_id == current_user.id) ? :create_announcements : :edit_announcements
      api_delegator = Itil::MoveWorkspaceDelegator.new({workspace_id: @announcement.workspace_id, privilege_name: edit_privilege}.stringify_keys)
      render_custom_errors(api_delegator, true) unless api_delegator.valid?
    end

    def build_object
      @item = @announcement = scoper.new
      @announcement.build_first_post
      @announcement.user = current_user
      @announcement.first_post.attributes = params[:itil_announcement].delete('post')
      @announcement.first_post.user = current_user
      @announcement.attributes = params[cname]
    end

    def unread_announcement_params
      announcement_fields = [:title, :replied_by_user,  :id, :created_at, :workspace_id]
      { root: false, methods: [:posted_by, :user_avatar] , only: announcement_fields}
    end

    def feature_name
      :forums
    end

    def sanitize_params
      # Remove checks after Ember Dashboard GA.
      params[cname][:user_id] = User.current.id if create?
      ParamsHelper.assign_and_clean_params(CLEAN_PARAMS, params[cname])
      sanitize_cc_list
      validate_workspace_id if params['workspace_id'].present? && action.eql?(:update)
      params[cname][:send_email] = "" if params[cname][:send_email] == false
      params[:announcement][:visibility] = Itil::Announcement::VISIBILITY_BY_SYMBOL[params[cname][:visibility].to_sym] if params[cname][:visibility].present?
      params[cname][:post] = permit_hash({ body_html: params[cname].delete(:body_html) }) if params[cname][:body_html].present?
      params[cname][:skip_format_date_time] = true
    end

    def sanitize_cc_list
      return unless params[cname].key?(:cc_list)
      params[cname][:cc_list] = params[cname][:cc_list].present? ? params[cname][:cc_list].join(', ') : ''
    end

    def accessible_permit_keys
      permitted_fields | ((create? && partner_migration?) ? ['created_at'] : [])
    end

    def validate_params
      params[cname] = params[:announcement]
      validator = ApiAnnouncementValidation.new(params[cname], nil, string_request_params?)
      render_custom_errors(validator, true) unless validator.valid?(action)
    end

    def permit_cname
      :announcement
    end

    # Have only private_api? check after Ember Dashboard GA (old Private API deprecation).
    def permitted_fields
      base_fields = create? ? WorkspaceStrategies::Helpers::Announcement.fetch('create_fields') : WorkspaceStrategies::Helpers::Announcement.fetch('update_fields')
      return (base_fields + WorkspaceStrategies::Helpers::Announcement.fetch('private_api_fields')) if private_api?
      base_fields
    end

    def validate_filter_params
      params.permit(*permitted_index_params, *ApiConstants::DEFAULT_INDEX_FIELDS)
      params[:state] ||= 'all'
      announcement_filter = AnnouncementsFilterValidation.new(params, nil, true)
      render_errors(announcement_filter.errors, announcement_filter.error_options) unless announcement_filter.valid?
    end

  def validate_workspace_id
    return if private_api?
    api_delegator = Itil::MoveWorkspaceDelegator.new({workspace_id: params['workspace_id'], privilege_name: :edit_announcements}.stringify_keys)
    render_custom_errors(api_delegator, true) unless api_delegator.valid?
  end

    # Have only private_api? check after Ember Dashboard GA (old Private API deprecation).
    def permitted_index_params
      if private_api?
        PRIVATE_API_INDEX_PARAMS
      else
        INDEX_WS_PARAMS
      end
    end

    def mark_announcement_as_read
      marked_as_read = false
      redis_key = Redis::RedisKeys.multi_key(:read_announcement_ids, current_account.id, current_user.id)
      begin
        retries ||= 0
        unless (marked_as_read = BaseRedis.sismember?(redis_key, @announcement.id))
          result = get_others_redis_sadd(redis_key, @announcement.id) 
          # current_account.clear_unread_announcements_cache
          marked_as_read = true
        end
      rescue => e
        NewRelic::Agent.notice_error(e, {:key => redis_key, 
          :value => result,
          :class => result.class.name,
          :uri => request.url,
          :referer => request.referer,
          :count => retries,
          :description => "Redis issue"})
        retry if (retries += 1) < 3
      end
      marked_as_read
    end

    def render_public_api_response(action)
      if action.eql?(:index)
        render_view(Itil::AnnouncementBlueprint, @announcements, 200, read_announcements: @read_announcements, action: action, view: :public_api, root: :announcements)
      else
        render_view(Itil::AnnouncementBlueprint, @announcement, 200, is_read: (@marked_as_read || false),  action: action, view: :public_api, root: :announcement)
      end
    end

    def render_private_show_response
      load_options = [user_sideload(false), group_sideload, agent_group_sideload, WorkspaceStrategies::Helpers::Announcement.fetch('department_sideload')]
      load_options.compact!
      options = {view: :private_api, root: :announcement, is_read: (@marked_as_read || false)}
      response_data = SideLoader.new(blueprint: Itil::AnnouncementBlueprint, object: @announcement, blueprint_options: options, load_options: load_options).render
      render_data(response_data)
    end

    def render_private_index_response
      load_options = load_options_from_include
      meta = ListMetaBuilder.new(@items)
      options = {view: :private_api, root: :announcements, meta: meta, read_announcements: @read_announcements}
      response_data = SideLoader.new(blueprint: Itil::AnnouncementBlueprint, object: @announcements, blueprint_options: options, load_options: load_options).render
      render_data(response_data)
    end

    def load_options_from_include
      load_options = []
      return load_options unless params[:include]
      params[:include] = params[:include].split(',').map!(&:strip)
      params[:include].each do |assoc|
        load_options << send("#{assoc}_sideload")
      end
      load_options
    end

    def user_sideload(plural_key = true)
      root_key = plural_key ? :users : :user
      SideLoadOption.new(:user, UserBlueprint, :support, root_key)
    end

    def department_sideload
      SideLoadOption.new(:departments, Itil::DepartmentBlueprint, :support, :departments)
    end

    def group_sideload
      SideLoadOption.new(:requester_groups, Itil::RequesterGroupBlueprint, :entity_meta_data, :groups)
    end

    def agent_group_sideload
      SideLoadOption.new(:groups, GroupBlueprint, :basic, :agent_groups)
    end

  def set_primary_workspace
    return if private_api?
    params['workspace_id'] ||= Workspace.primary_workspace_display_id
  end
end
