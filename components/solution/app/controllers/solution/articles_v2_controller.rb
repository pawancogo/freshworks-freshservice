# frozen_string_literal: true

class Solution::ArticlesV2Controller < Solution::ApplicationController
  include Helpdesk::TagMethods
  include ReorderUtilityConcern
  include FreshmarketerConcern
  include GettingStarted::AccountOnboardingConcern
  include Freddy::FreddyCopilotMetricsConcern
  include Solution::SoftDeleteFilter
  include Solution::DeleteRestoreConcern
  include Solution::ArticlesBulkRestoreConcern

  skip_before_action :load_object, only: [:reorder, :bulk_update_user_id, :bulk_delete, :bulk_update_status, :bulk_update_folder_id, :generate, :clone, :meta, :bulk_restore, :filter]

  around_replica_for(actions: %i[show index search filter])
  before_action :check_if_valid_req, only: :send_for_approval
  before_action :check_if_parent, only: :outdate_child_articles
  before_action :validate_params, only: [:create, :update, :send_for_approval, :outdate_child_articles]
  before_action :sanitize_params, only: [:create, :update]
  before_action :validate_filter_params, only: [:index, :bulk_update_user_id, :bulk_delete, :bulk_update_status, :bulk_update_folder_id, :clone, :bulk_restore]
  before_action :load_folder, only: :bulk_update_folder_id
  before_action :check_author_privilege, only: [:create, :update, :bulk_update_user_id]
  before_action :check_folder_permission, except: [:index, :bulk_update_user_id, :bulk_delete, :bulk_update_status, :bulk_update_folder_id, :increment_insert_count, :search, :filter, :generate, :clone, :bulk_restore, :meta]
  before_action :set_current_category, only: :index
  before_action :build_object, only: :create #moving build object to the last after all validations
  before_action :filter_update_param_ids, only: [:bulk_update_user_id,:bulk_update_status, :bulk_update_folder_id]
  before_action :filter_delete_param_ids, only: [:bulk_delete]
  before_action :filter_restore_param_ids, only: [:bulk_restore]
  before_action :is_approval_requested?, only: [:send_for_approval, :update]
  before_action :user_has_multilingual_access?, only: [:show]
  before_action :validate_user_search_scope, :can_assume_passed_user, only: [:search, :filter]
  before_action :validate_folder, only: [:bulk_update_status, :bulk_update_folder_id], if: -> { params[:folder_id].present? }
  before_action :check_reorder_privilege, only: [:reorder]
  before_action :check_version_update, only: [:update]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def show
    render_view(Solution::ArticleBlueprint, @item, 200, view: api_view, root: :article)
  end

  def create
    if @item.save
      send_article_generator_logs if @item.generative_ai?
      render_view(Solution::ArticleBlueprint, @item, 201, view: :public_api_show, root: :article)
    else
      render_custom_errors(@item)
    end
  end

  def update
    if Account.current.mee_article_clone?
      assign_protected
      publish_transition = publishing_action?
      if @item.update(article_params)
        send_article_generator_logs if @item.generative_ai? && !publish_transition
        render_view(Solution::ArticleBlueprint, @item, 200, view: api_view, root: :article)
      else
        render_custom_errors
      end
    else
      super
      return if performed?
      render_view(Solution::ArticleBlueprint, @item, 200, view: api_view, root: :article)
    end
  end

  def search
    @response_data = search_articles
    render '/response', status: :ok
  end

  def filter
    ft_search = Solution::Article::FullTextSearch.new(params: params)
    render_data Solution::ArticleBlueprint.render_as_hash(
      ft_search.call,
      view: :private_api,
      root: :articles,
      meta: ft_search.meta
    )
  end

  def clone
    bulk_clone_articles.call
    if bulk_clone_articles.success?
      head :no_content
    else
      @response_data = bulk_clone_articles.partial_response_summary
      render "/response", status: :partial_content
    end
  end

  def index
    access_denied and return if params[:filter].eql?('assigned_approvals') && !has_approvals_feature?
    if params[:folder_id]
      check_folder_permission
      return if performed?
    end
    @options = { view: :public_api, root: :articles }
    if @current_folder && !private_api? # in case of public API
      local_scoper = apply_deleted_filter(@current_folder.articles)
      load_objects(local_scoper)
    else # in case of private API
      head(:forbidden) && return unless private_api?
      @options[:view] = is_native_mobile? ? :private_api_mobile : :private_api
      process_filter_view
    end
    render_view(Solution::ArticleBlueprint, @items, 200, @options)
  end

  def meta
    render_data(build_articles_meta_result, status: :ok)
  end

  def generate
    freddy_generate_article.call
    if freddy_generate_article.success?
      render_data(freddy_generate_article.body, status: :ok)
    else
      render_base_error(:internal_error, 500)
    end
  end

  def reset_ratings
    @item.transaction do
      @item.thumbs_up = 0
      @item.thumbs_down = 0
      @item.save
      @item.votes.destroy_all
    end
    render_view(Solution::ArticleBlueprint, @item, 200, view: :public_api, root: :article)
  end

  def reorder
    super
    update_children_position
  end

  def user_has_multilingual_access?
    return if @item.parent? || account.features_included?(:kbase_multilingual)
    render_request_error(:access_denied, 403)
  end

  %w(user_id status folder_id).each do |param|
    define_method("bulk_update_#{param}") do
      param = param.to_sym
      new_value = params[cname][param]
      failed_ids =[]
      @items.each do |item|
        (failed_ids << item.id) and next if item.approval_requested?
        update_params = { param => new_value }
        update_params.merge!({folder_id: params[cname][:folder_id]}) if can_update_folder?(param, params[cname][:folder_id], item)
        status = item.update(update_params)
        # not using errors thrown from item.update as in bulk_update_status of articles with approval_settings we donot allow 
        # publishing the article nor do we store error in model as same callback(check_folder_settings) is used for publish action also.
        failed_ids << item.id if !status || (item.public_send(param) != new_value)
      end
      render_bulk_update_response(@unprivileged_ids.size, @unprivileged_ids.size + @items.size,failed_ids.size)
    end
  end

  # Bulk delete action (soft delete when feature flag is enabled, otherwise permanent delete)
  def bulk_delete
    if current_account.er_solution_soft_delete?
      @items.each { |item| item.soft_delete!(current_user) }
    else
      @items.each(&:destroy)
    end

    # Render response - override in controllers if custom response format is needed
    render_bulk_delete_response
  end

  # Override to provide custom response format for articles
  def render_bulk_delete_response
    render_bulk_update_response(@unprivileged_ids.size, @unprivileged_ids.size + @items.size)
  end

  # Render response for bulk_restore (same pattern as bulk_delete)
  def render_bulk_restore_response
    total_count = @ids_from_params&.size || (@unprivileged_ids.size + @items.size)
    failed_count = @restore_failed_count || 0
    render_bulk_update_response(@unprivileged_ids.size, total_count, failed_count)
  end

  def increment_insert_count
    @item.increment_count(:inserted_into_tickets, {ticket_id: params[:tkt_id]})
    head :ok
  end

  def send_for_approval
    @item.approvals.destroy_all if @item.approvals
    approval_settings = @item.folder.approval_settings
    if approval_settings
      approval_type = approval_settings[:approval_type]
      valid_approver_ids = current_account.agents_from_cache.map(&:user_id) & approval_settings[:approver_ids]
      valid_approver_ids.each { |member_id| create_approval(member_id, approval_type) }
      if Account.current.mee_article_lifecycle?
        @item.status = Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review]
      else
        @item.status = Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft]
      end
      @item.save
    end
    @item.approvals.reload
    #can be removed if article and approvals are inverse of each other. using this hack to prevent unnecessarily
    #loading article associations(folder, category etc) again.
    @item.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    render_view(Solution::ArticleBlueprint, @item, 200, view: :private_api_show, root: :article)
  end

  def outdate_child_articles
    @item.children.update_all(outdated: true)
    render_view(Solution::ArticleBlueprint, @item, 200, view: api_view, root: :article)
  end

  private

  def update_children_position
    reorder_scoper.each { |article|  article.children.update_all(position: article.position) }
  end

  def freddy_generate_article
    @_freddy_generate_article ||= ::Freddy::GenerativeAi::GenerateArticle.new(params: params)
  end

  def bulk_clone_articles
    @_bulk_clone_articles ||= Solution::BulkCloneArticles.new(params: params)
  end

  def api_view
    private_api? ? :private_api_show : :public_api_show
  end

  def validate_user_search_scope
    render_request_error(:email_not_found, 422) unless search_user_scope
  end

  def search_user_scope
    @_search_user_scope ||= begin
      return current_user if valid_search_user_email?
      current_account.users.find_by(email: params[:user_email])
    end
  end

  def can_assume_passed_user
    return if valid_search_user_email?
    render_request_error(:access_denied, 403) unless is_allowed_to_assume?(search_user_scope)
  end

  def valid_search_user_email?
    params[:user_email].blank? || params[:user_email] == current_user.email
  end

  def search_articles
      Articles::ApiSearch.new(params: params, user: search_user_scope).call
  end

  def scoper
    articles = current_account.solution_articles.from_non_archived_workspaces.includes(:user, :attachments, :current_version, folder: :category)
    apply_deleted_filter(articles)
  end

  def scoper_with_managing_groups
    scoper.preload(folder: [managing_group_folder: :group_accesses])
  end

  def set_current_category
    return unless params[:category_id].present?
    category_scope = WorkspaceStrategies::Helpers::Solution.fetch(:scoper, current_portal).solution_categories
    # Use with_deleted scope when filter=trash to allow viewing articles in deleted categories
    category_scope = category_scope.with_deleted if Solution::SoftDeleteFilter.trash_view?(params)
    @category = category_scope.find_by(id: params[:category_id])
    render_base_error(:absent_in_db, 404, resource: 'category', attribute: 'category_id') unless @category
  end

  def reorder_scoper
    @current_folder.articles.where(id: params[:reorderlist].keys)
  end

  def set_current_folder
    @current_folder ||= begin
      folder_id = params[:folder_id] || @item&.folder_id
      if folder_id
        folder_scope = current_account.folders
        # Use with_deleted scope when filter=trash or when viewing a soft-deleted article
        use_with_deleted = (params[:filter] == 'trash' || @item&.deleted?) && current_account.er_solution_soft_delete?
        folder_scope = folder_scope.with_deleted if use_with_deleted
        folder_scope.find_by(id: folder_id.to_i)
      end
    end
  end

  def load_folder
    set_current_folder
    render_errors({ folder_id: "can't be blank" }) unless @current_folder
  end

  def validate_params
    param_data = params[:id] ? params[cname].merge(id: params[:id]) : params[cname]
    article = Solution::ArticleValidation.new(param_data, nil, string_request_params?)
    render_custom_errors(article, true) unless article.valid?(action)
  end

  def accessible_permit_keys
    fields = (params[cname][:url].present? || @item&.external?) ? WorkspaceStrategies::Helpers::Solution.fetch(:external_article_permitted_params) : WorkspaceStrategies::Helpers::Solution.fetch(:article_permitted_params)
    fields |= ['created_at'] if create? && partner_migration?
    fields
  end

  def author
    @author ||= begin
      params[cname][:user_id].present? ? current_account.users.where(helpdesk_agent: true).find_by(id: params[cname][:user_id].to_i) : current_user
    end
  end

  #Check if the user_id provided in params has appropiate privilege for the action
  def check_author_privilege
    return if author&.privilege?(:publish_solution)
    if author
      render_request_error(:no_publish_solution_privilege, 403)
    else
      render_errors({user_id: I18n.t("solutions.errors.user_not_found")})
    end
  end

  def validate_folder
    check_folder_permission
  end

  #Check if the user_id provided in params can see the specified folder. If no user_id given, current user's folder visibility is checked.
  def check_folder_permission
    set_current_folder
    render_errors({ folder_id: "can't be blank" }) and return unless @current_folder
    curr_obj = publish_draft_article? ? @current_folder : (@item || @current_folder)
    curr_obj = curr_obj.root_folder if curr_obj.parent
    check_folder_user_entities.each do |agent|
      return if performed? || !agent
      next if curr_obj.is_managed_by?(agent) || (action.in?([:show, :index]) && @current_folder.visible?(agent))
      render_request_error(:folder_access_denied, 403, user_id: agent.id, folder_id: @current_folder.id)
    end
  end

  # To check if author and logged in user has access to the folder
  def check_folder_user_entities
    user_entities = [ current_user ]
    user_entities << author if params[cname] && params[cname][:user_id]
    user_entities
  end

  def check_reorder_privilege
    render_request_error(:reorder_request_denied, 403, user_id: current_user.id) unless current_user.privilege?(:manage_solutions)
  end

  def check_version_update
    return unless Account.current.mee_kbase_author_collab?
    return if !params[:current_version] || can_update_article?
    render_request_error(:article_version_mismatch, 400, user_id: current_user.id)
  end

  def can_update_article?
    params[:current_version].eql?(@item.current_version&.id.to_s)
  end

  def validate_filter_params
    filter = Solution::ArticlesFilterValidation.new(filter_params, nil, true)
    render_errors(filter.errors, filter.error_options) unless filter.valid?(action)
  end

  def filter_params
    @filter_params ||= params.permit(*ApiProjectConstants::INDEX_FIELDS, :folder_id, :category_id, :status, :ids, :user_id, :dir, :sort_by, :workspace_id, { cname => {} }, :filter, :language, :outdated, :included_workspaces, :excluded_workspaces, :destination_folder_id, :include_translated)
  end

  def sanitize_params
    prepare_array_fields [:tags, :attachments]
    ParamsHelper.assign_and_clean_params({ article_type: :art_type }, params[cname])
    return if Account.current.mee_article_clone?
    remove_attachment_params
    remove_tag_params
  end

  def remove_attachment_params
    @attachments = params[cname].delete(:attachments)
    @cloud_files = params[cname].delete(:cloud_attachments)
  end

  def remove_tag_params
    return unless params[cname][:tags]
    @tags = construct_tags(params[cname].delete(:tags))
  end

  def build_object
    @item = current_account.solution_articles.new(article_params)
    assign_protected
  end

  def valid_content_type?
    return true if super
    request.content_mime_type.ref.eql?(:multipart_form)
  end

  def article_params
    if current_account.mee_article_clone?
      params[cname].except(:attachments, :cloud_attachments, :tags)
    else
      params[cname]
    end
  end

  def assign_protected
    @item.user = current_user unless @item.user
    if Account.current.mee_article_clone?
      @item.tags = construct_tags(params[cname][:tags]) if params[cname][:tags]
      associate_attachments_and_assign_version_params
    else
      @item.tags = @tags if @tags
      assign_version_attachments
      assign_attachment_params
    end
  end

  def associate_attachments_and_assign_version_params
    Articles::AttachmentAssociationHandlerV2.new(params: params[cname].merge(article: @item)).call
  end

  def assign_attachment_params
    return unless attachment_params_present?
    Articles::AttachmentAssociationHandler.new(item: @item, attachments: @attachments, cloud_files: @cloud_files).call
  end

  def attachments_from_params
    params.slice(:attachments, :cloud_attachments)
  end

  def private_attachment_params
    { private_attachments: attachments_from_params.merge(cloud_file_ids_before_update: @item.cloud_files.filter_map(&:id)) }
  end

  def public_attachment_params
    { public_attachments: attachments_from_params.merge(attachment_ids_before_update: @item.attachments.filter_map(&:id)) }
  end

  def assign_version_attachments
    @item.attachment_params = private_api? ? private_attachment_params : public_attachment_params
  end

  def attachment_params_present?
    @attachments || @cloud_files
  end

  def filter_update_param_ids
    ids = params.dig(cname, :ids) || params[:ids].split(',').map(&:to_i)
    check_load_privilege(ids, :publish_solution)
  end

  def filter_delete_param_ids
    ids = params.dig(cname, :ids) || params[:ids].split(',').map(&:to_i)
    check_load_privilege(ids, :delete_solution)
  end

  def filter_restore_param_ids
    ids = (params[:ids].presence || '').split(',').map(&:to_i)
    @ids_from_params = ids
    check_load_privilege(ids, :delete_solution, only_deleted: true)
  end

  def check_load_privilege(ids, privilege, only_deleted: false)
    # When only_deleted is true (e.g. bulk_restore), scoper already has only_deleted via apply_deleted_filter
    has_all_solutions_permission = current_user.agent.all_solutions_permission(privilege)

    if current_user.agent? && has_all_solutions_permission
      @items = scoper.where(id: ids)
    elsif current_user.agent? && current_user.agent.all_solutions_in_atleast_one_workspace(privilege)
      folder_ids = managing_folder_ids_for_privilege(privilege, only_deleted)
      @items = scoper_with_managing_groups.where(id: ids, folder_id: folder_ids, workspace_id: current_user.user_workspace_ids(privilege))
    elsif current_user.agent? && current_user.agent.group_solutions_permission(privilege)
      folder_ids = managing_folder_ids_for_privilege(privilege, only_deleted)
      @items = scoper_with_managing_groups.where(id: ids, folder_id: folder_ids, workspace_id: current_user.user_workspace_ids(privilege))
    elsif current_user.agent? && current_user.agent.assigned_solutions_permission(privilege)
      folder_ids = managing_folder_ids_for_privilege(nil, only_deleted)
      @items = scoper_with_managing_groups.where(id: ids, folder_id: folder_ids, user_id: current_user.id)
    else
      @items = scoper.none
    end
    drafts_folder_articles_scope = drafts_folder(include_deleted: only_deleted)&.articles
    drafts_folder_articles = only_deleted ? drafts_folder_articles_scope&.only_deleted&.where(id: ids) : drafts_folder_articles_scope&.where(id: ids)
    @items = @items + drafts_folder_articles if drafts_folder_articles.present?
    params[:ids] = @items.map(&:id)
    @unprivileged_ids = ids - params[:ids]
  end

  def managing_folder_ids_for_privilege(privilege, include_deleted)
    base_folders = Solution::Folder.all_managing_folders(current_account, privilege, include_deleted: include_deleted)
    return base_folders.ids unless include_deleted

    Solution::Folder.include_deleted_descendants(base_folders).ids
  end

  def process_filter_view
    # this will return visible and managing articles based on account or category or folder
    local_scoper = fetch_articles
    if params[:filter].eql?('assigned_approvals')
      approvable_ids = Itil::Approval.pending_solution_approvals(current_user.id).select(:approvable_id)
      local_scoper = local_scoper.includes(:approvals).where(id: approvable_ids)
      @options[:view] = :current_user_approvals
    elsif params[:filter].eql?('insights')
      local_scoper = local_scoper.unhelpful
    elsif params[:filter].eql?('untranslated')
      articles = local_scoper.untranslated_articles(params[:language])
      all_articles_view = true
    else
      all_articles_view = true
    end
    articles = ordered_articles(local_scoper) unless params[:filter].eql?('untranslated')
    load_objects(articles)
    ActiveRecord::Associations::Preloader.new(records: @items, associations: :children).call
    preload_deleted_associations if Solution::SoftDeleteFilter.trash_view?(params)
    add_meta_data(articles)
    add_managing_by_to_meta if all_articles_view
  end

  def fetch_articles
    if @current_folder
      articles = scoper.where(folder_id: @current_folder.id)
      articles = apply_default_sorting(articles) if params[:sort_by].nil?
    else
      if all_solutions_permission?
        if @category
          # Use with_deleted scope when filter=trash to include deleted folders
          folder_scope = Solution::SoftDeleteFilter.trash_view?(params) ? @category.folders.with_deleted : @category.folders
          folder_ids = folder_scope.ids
        end
        articles = folder_ids.nil? ? scoper : scoper.where(folder_id: folder_ids)
      else
        if params[:filter].eql?('insights')
          folder_ids = Solution::Folder.all_managing_folders(current_account).pluck(:id)
        else
          # Use with_deleted scope when filter=trash to include deleted folders
          folder_scope = Solution::Folder.all_visible_and_managing_folders(@category || current_account)
          if Solution::SoftDeleteFilter.trash_view?(params)
            folder_scope = folder_scope.with_deleted
            folder_scope = Solution::Folder.include_deleted_descendants(folder_scope)
          end
          folder_ids = folder_scope.ids
        end
        articles = scoper_with_managing_groups.where(folder_id: folder_ids)
      end
      articles = articles.order('solution_articles.updated_at desc') if params[:sort_by].nil?
    end
    articles
  end

  def ordered_articles(articles)
    Articles::OrderBy.new(articles: filtered_articles(articles), params: filter_params).call
  end

  def filtered_articles(articles)
    Solution::ArticleFilterScope.new(articles: articles, params: filter_params).call
  end

  def add_meta_data(articles)
    @options[:meta] = { count: articles.size, page: page, per_page: per_page }
  end

  def add_managing_by_to_meta
    if current_user.agent.all_solutions_permission(:publish_solution) || current_user.agent.all_solutions_permission(:delete_solution)
      @options[:meta][:managed_by] = @items.map(&:id)
    else
      can_manage_folder_ids = Solution::Folder.all_managing_folders(current_account).pluck(:id)
      @options[:meta][:managed_by] = []
      @items.each do |article|
        @options[:meta][:managed_by].push(article.id) if can_manage_folder_ids.include?(article.folder_id)
      end
    end
  end

  def all_solutions_permission?
    current_user.agent.all_solutions_permission
  end

  def permit_fields
    [:folder_id, reorderlist: {}]
  end

  def clear_reorder_cache(objects)
    current_account.incr_portal_cache_version
  end

  def check_article_permission
    access_denied unless @item.is_managed_by?(current_user)
  end

  def create_approval(member_id, approval_type)
    approval = @item.approvals.build
    approval.user_id = current_user.id
    approval.member_id = member_id
    approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    approval.approval_type = approval_type
    if current_account.features_included?(:delegate_approvals)
      delegatee_id = Itil::Delegation.current_delegation(member_id)&.delegatee_id
      #handling delegatee_id assginment here as requesters cannot be assigned as delegatee for article approvals.
      approval.delegatee_id = delegatee_id if current_account.agents_from_cache.any?{ |agent| agent.user_id.eql?(delegatee_id) }
    end
  end

  def is_approval_requested?
    unless has_approvals_feature? && @item.approval_status.nil?
      #approval_status is nil for articles within folders which do not have approval_settings configured.
      render_request_error(:cannot_edit_approval_requested_article, 206) if @item.approval_requested?
    end
  end

  def has_approvals_feature?
    @solution_approvals ||= current_account.features_included?(:solution_approvals)
  end

  def validate_action_feature?
    Solution::Constants::ACTION_FEATURES.include?(params[:action])
  end

  def requires_feature_for_send_for_approval
    requires_feature(:solution_approvals)
  end

  def requires_feature_for_generate
    render_request_error(:require_feature, 403, feature: :freddy_copilot) unless current_account.sa_generator_enabled?
  end

  def render_bulk_update_response(unprivileged_count, total_count,failed_count = 0)
    if failed_count == 0 && unprivileged_count == 0
      status = 200
      @response_data = { success: true }
    else
      status = 206
      @response_data = { 
        success: "partial",
        success_count: total_count - (unprivileged_count + failed_count),
        total_count: total_count,
        failed_count: failed_count,
        unprivileged_count: @unprivileged_ids.size
      }
    end
    render "/response", status: status
  end

  def check_if_valid_req
    render_request_error(:cannot_send_external_articles_for_approval, 403) && return if @item.external?
    render_request_error(:cannot_send_article_for_approval, 403) && return unless @item.folder.approval_settings
    render_request_error(:not_owner_of_article, 403) && return if @item.user_id != current_user.id
    render_request_error(:should_not_be_published_article, 403) if @item.published?
  end

  def check_if_parent
    render_request_error(:cannot_outdate_child_articles, 403) unless @item.parent?
  end

  def can_update_folder?(param, folder_id, item)
    param == :status && folder_id.present? && item.folder.id == drafts_folder&.id
  end

  def publish_draft_article?
    action == :update && params[:status].present? && params[:folder_id].present?
  end

  def drafts_folder(include_deleted: false)
    @drafts_folder ||= Solution::Folder.drafts_folder(include_deleted: include_deleted)
  end

  def publishing_action?
    status_set_to_published? && not_already_published?
  end

  def not_already_published?
    @item.status.to_s != Solution::Constants::STATUS_KEYS_BY_TOKEN[:published].to_s
  end

  def status_set_to_published?
    status = params[:status].presence || params.dig(cname, :status)
    status.present? &&
      status.to_s == Solution::Constants::STATUS_KEYS_BY_TOKEN[:published].to_s
  end

  def send_article_generator_logs
    event_type = Freddy::CopilotConstants::SAG_ACTIONS[:SUGGESTED_RESPONSE_ACCEPTED]
    log_copilot_metrics(event_type: event_type, context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:ARTICLE_GENERATOR], ticket_ids: '', extra_params: { initiated_by: current_user.id, article_id: @item.id })
    send_copilot_analytics(action: event_type, article: @item)
  end

  def send_copilot_analytics(action:, article:)
    return unless current_user.copilot_abilities_role?
    Freddy::CopilotReportsGenerate.new(params: {
      action: action,
      context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:ARTICLE_GENERATOR],
      article_id: article.id,
      user_id: current_user.id
    }).call
  end

  # overriding this method to allow update for drafts article by any agent.
  def allowed_to_access?
    return true if action.eql?(:generate) && (current_account.freddy_copilot_exception? || privilege?(:helpdesk_actions))
    return super unless params[:action] == 'update' || params[:action] == 'destroy'
    item = scoper.where(folder_id: drafts_folder&.id, id: params[:id])
    item.present? ? true : super
  end

  # For restore/permanent_delete the article is soft-deleted so load_object returns nil and workspace_id falls
  # through to validatable_workspace_id. We supply the article's workspace_id here so super works correctly.
  def validatable_workspace_id
    if params[:workspace_id].present? && params[:id].present? && params[:action].to_sym.in?([:permanent_delete, :restore])
      current_account.solution_articles.with_deleted.where(id: params[:id]).pick(:workspace_id)
    else
      super
    end
  end

  # ==========================================
  # Soft Delete Helper Methods
  # ==========================================

  def preload_deleted_associations
    return if @items.blank?

    ActiveRecord::Associations::Preloader.new(
      records: @items,
      associations: { all_folders: :all_categories }
    ).call
  end

  # Apply default sorting: updated_at desc for trash view, position asc for folder view, updated_at desc for non-folder view
  def apply_default_sorting(articles)
    if Solution::SoftDeleteFilter.trash_view?(params)
      articles.order('solution_articles.updated_at desc')
    else
      articles.order('position asc')
    end
  end

  # Check if user has privilege to restore articles
  # Restore requires delete_solution privilege since it's undoing a delete
  # Override load_object to include soft-deleted articles for show action
  def load_object(items = scoper)
    if [:show, :permanent_delete, :restore].include?(params[:action].to_sym) && current_account.er_solution_soft_delete?
      @item = items.with_deleted.find_by(id: params[:id])
      load_parent_with_deleted if @item && params[:action].to_sym == :show
    else
      @item = items.find_by(id: params[:id])
    end
    log_and_render_404 unless @item
  end

  # So article show (e.g. blueprint/ArticleTranslationsTransformer) can use article.parent when parent is soft-deleted
  def load_parent_with_deleted
    return unless @item.parent_id.present? && @item.parent.nil?
    @item.parent = current_account.solution_articles.with_deleted.find_by(id: @item.parent_id)
  end

  def build_articles_meta_result
    scope = current_account.solution_articles.only_deleted

    if params[:article_id].present?
      article = current_account.solution_articles.only_deleted.find(params[:article_id])
      scope = scope.where(parent_id: article.id)
    elsif params[:folder_id].present?
      folder = current_account.folders.only_deleted.find(params[:folder_id])
      scope = scope.where(folder_id: [folder.id] + folder.descendants.only_deleted.ids)
    end

    { count: { articles: scope.where(language: params[:language]).count } }
  end

  # Override to extract IDs specific to articles
  def ids_from_params
    params.dig(:solution_article, :ids) || (params[:ids].presence || '').split(',').map(&:to_i)
  end

  # Since wrap params arguments are dynamic & needed for checking if the resource allows multipart, placing this at last.
  wrap_parameters(:articles_v2, format: [:json, :multipart_form])
end
