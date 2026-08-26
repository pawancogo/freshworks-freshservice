class Helpdesk::TagsController < ApplicationController
  include Demo::RestrictActions
  include Itil::RouteHelper

  helper Helpdesk::TicketsHelper

  before_action :set_selected_tab, :set_current_workspace, :check_user_workspace, :check_privilege
  verify_workspace_access! mod: :tags
  around_replica_for(actions: %i[index])
  before_action :sanitize_tag_name, only: :rename_tags
  before_action :check_global_access, only: :destroy

  include HelpdeskControllerMethods

  def index
    sort_order = (params[:sort] || cookies[:tag_sort_key] || :activity_desc).to_sym
    sort_order = Helpdesk::Tag::SORT_SQL_BY_KEY.has_key?(sort_order) ? sort_order : :activity_desc
    @tags = scoper.where(deleted: false).sort_tags(sort_order).tag_search(params[:name])
    @tags = @tags.where(id: Array(params[:tag_id])) if params[:tag_id].present?
    @tags = @tags.paginate(page: params[:page], per_page: 50)

    fetch_module_tags_count

    cookies[:tag_sort_key] = sort_order
    if params[:sort].present? and params[:page].blank?
      render :partial => "sort_results"
    end

  end

  def rename_tags
    tag = scoper.find_by(id: params[:tag_id])
    same_name_tags = Helpdesk::Tag.where(["name = ? and id != ?", params[:tag_name], params[:tag_id]]).count
      if same_name_tags > 0
        stat = "existing_tag"
      else
        stat = "success"
        tag.update_attribute(:name, params[:tag_name])
      end
    render :json => {:status => stat, :name => tag.name }
  end

  def merge_tags
    tag = scoper.find_by(id: params[:tag_id])
    tag_to_merge = Helpdesk::Tag.where.not(id: params[:tag_id]).find_by(name: params[:tag_name])
    tag.update_columns(deleted: true)
    SidekiqWorker.enqueue(MergeTags, { parent_tag_id: tag_to_merge.id, child_tag_id: tag.id })
    flash[:notice] = I18n.t('ticket.tags.destroy_enqueue')
    head :ok
  end

  def remove_tag
    begin
      RequestStore.store[:bulk_tag_update] = true
      tag_uses = tag_uses_scoper.where(taggable_type: params[:tag_type], tag_id: params[:tag_id])
      removed_taguses_count = tag_uses.size
      tag_uses.destroy_all

      tag = Account.current.tags.find_by(id: params[:tag_id])
      tag.update(tag_uses_count: (tag.tag_uses_count - removed_taguses_count))

      clear_tags_from_cache
      render json: {tag_uses_removed_count: removed_taguses_count }
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  def autocomplete
    items = scoper.where("deleted = ? AND name LIKE ?", false, "#{params[:v]}%").limit(30)

    r = {:results => items.map {|i| {:id => autocomplete_id(i), :value => i.send(autocomplete_field)} } }

    respond_to do |format|
      format.json { render :json => r.to_json }
    end
  end

  def sanitize_tag_name
    params[:tag_name].strip!
  end

  def destroy
    SidekiqWorker.enqueue(DestroyTags, {tag_ids: @items.collect(&:id), workspace_id: Workspace.current.display_id })
    respond_to do |expects|
      expects.html do
        flash[:notice] = I18n.t('ticket.tags.destroy_enqueue')
        redirect_to after_destroy_url
      end
    end
  end

  protected
  
   def set_selected_tab
      @selected_tab = :admin
   end
   
   def after_destroy_url
      resource_locator('tags', :index)
   end

   def fetch_module_tags_count
      tag_ids = @tags.map(&:id)
      @ticket_tags = Helpdesk::TagUse.tickets_count(tag_ids).each_with_object({}) { |r,tags_map| tags_map[r[:tag_id]] = r. ticket_count }
      @contact_tags = Helpdesk::TagUse.contacts_count(tag_ids).each_with_object({}) { |r,tags_map| tags_map[r[:tag_id]] = r. contact_count }
      @article_tags = Helpdesk::TagUse.articles_count(tag_ids).each_with_object({}) { |r,tags_map| tags_map[r[:tag_id]] = r. article_count }
   end

  private

  def check_global_access
    # MSP TODO: Need to handle it in a generic way
    return false unless Account.current.itsm?
    return true if current_user.ws_global_access?(:admin_tasks) || current_user.ws_global_access?(:manage_fields_and_tags)
    tag_ids = params['ids'].map { |x| x.split('-')[0] }
    requester_tags = Account.current.global_workspace_from_cache.memoized_tags.where(id: tag_ids)
    return true if requester_tags.blank?
    flash[:error] = I18n.t('ticket.tags.destroy_failure')
    redirect_to resource_locator('tags', :index) and return
  end

  # MSP TODO: Need to handle this if check in a generic way
  def clear_tags_from_cache
    if Account.current.itsm?
      Workspace.current.clear_tags_from_cache
    else
      Account.current.clear_tags_from_cache
    end
  end

  def scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :tags, workspace: Workspace.current).call
  end

  def tag_uses_scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :tag_uses, workspace: Workspace.current).call
  end
end
