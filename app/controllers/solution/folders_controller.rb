# encoding: utf-8
class Solution::FoldersController < ApplicationController
  helper AutocompleteHelper

  before_action :render_404, unless: -> { api_call? || is_native_mobile? }
  before_action :set_native_mobile, only: :show
  before_action :change_params_hash_key, :validate_department_visibility, only: [:create,:update], if: :api_call?
  before_action :load_category, only: [:show, :update, :destroy, :create]
  before_action :fetch_new_category, only: [:create, :update]
  before_action :load_folder, only: [:show, :update, :destroy]
  before_action :check_folder_permission, only: [:show, :update, :destroy]
  before_action :validate_customers, only: [:create, :update], if: :departments_visibility?
  before_action :validate_groups, only: [:create, :update], if: :groups_visibility?
  before_action :validate_requester_groups, only: [:create, :update], if: :requester_groups_visibility?
  before_action :validate_workspaces, only: [:create, :update], if: :workspaces_visibility?
  before_action :visibility_check_for_api, :set_access_type, only: [:create, :update]
  before_action :validate_managing_group_attributes, only: [:create, :update]
  
  def show
    respond_to do |format|
      format.json {
        json = @folder.as_json
        json["folder"].merge!(@folder.mobile_articles_json(articles_scope))
        render json: json
      }
      format.nmobile { render json: @folder.to_mob_json }
    end
  end

  def create
    current_category = current_account.solution_categories.find(params[:category_id])
    folder = current_category.folders.new(params[nscname])
    folder.category_id = @new_category.id
    if folder.save
      render json: folder,  status: :created
    else
      render json: folder.errors,  status: :unprocessable_entity
    end
  end

  def update
    if params[nscname]["group_folder_attributes"] && @folder.group_folder
      params[nscname]["group_folder_attributes"]["id"] = @folder.group_folder.id
    end
    if params[nscname]["managing_group_folder_attributes"] && @folder.managing_group_folder
      params[nscname]["managing_group_folder_attributes"]["id"] = @folder.managing_group_folder.id
    end
    @folder.category_id = @new_category.id
    @folder.workspace_id = @new_category.workspace_id

    if @folder.update(params[nscname])
      render json: @folder, status: :ok
    else
      render json: @folder.errors, status: :unprocessable_entity
    end

  end

  def destroy
    @folder.destroy unless @folder.is_default?
    
    head :ok
  end


 protected

  def nscname
    @nscname ||= controller_path.gsub('/', '_').singularize
  end
  
  private
    def articles_scope
      Mobile::Actions::Solution::Folder::ARTICLE_JSON.merge(include: {})  
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      [:category_id, :name, :description, :visibility, department_folders_attributes: department_id_permit_key,
        group_folder_attributes: [ { requester_group_ids: [], department_ids: [], group_ids: [] }, :access_type],
        managing_group_folder_attributes: [ { group_ids: [] }, :access_type]]
    end

    def department_id_permit_key
      return [:department_id] unless params[nscname].dig(:department_folders_attributes, :department_id)&.kind_of?(Array)
      { department_id: [] }
    end

    def change_params_hash_key
      department_folders_attributes = params[nscname].delete(:department_folders_attributes)
      return unless params[nscname][:visibility] == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments] && department_folders_attributes
      params[nscname][:group_folder_attributes] = department_folders_attributes
      params[nscname][:group_folder_attributes][:department_ids] = params[nscname][:group_folder_attributes].delete(:department_id)
    end

    def validate_department_visibility
      if (params[nscname][:visibility] == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments] && 
        (params[nscname][:group_folder_attributes].blank? || params[nscname][:group_folder_attributes][:department_ids].blank?))
        render :json => {error: "department id can not be empty if visibility is #{params[nscname][:visibility]}"}, status: 400
      end
    end

    def portal_scoper
      current_portal.solution_categories
    end

    def load_category
      @category = portal_scoper.find_by!(id: params[:category_id])
    end

    def fetch_new_category
      if params[:solution_folder][:category_id]
        @new_category = portal_scoper.find_by(id: params[:solution_folder][:category_id])
      end
      @new_category ||= @category
    end

    def validate_customers
      params[nscname][:group_folder_attributes] ||= {} 
      department_ids = (department_search_enabled? ? 
        params[nscname][:group_folder_attributes][:department_ids][0].split(",") : 
        params[nscname][:group_folder_attributes][:department_ids]) || []
      department_ids = current_account.departments.where("id in (?)",department_ids).pluck(:id) unless department_ids.blank?
      params[nscname][:group_folder_attributes][:department_ids] = department_ids.presence || []
      params[nscname][:group_folder_attributes][:group_ids] = params[nscname][:group_folder_attributes][:requester_group_ids] = []
    end

    def visibility_check_for_api
      if params[nscname]
        if [Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups], 
          Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments], Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces]].exclude?(params[nscname][:visibility].to_i)
            params[nscname].delete(:group_folder_attributes)
        end
      end
    end

    def load_folder
      return @folder = @category.folders.includes(eager_load_articles).find(params[:id]) if is_native_mobile?
      @folder = @category.folders.find(params[:id])
    end

    def check_folder_permission
      unless @folder and (@folder.is_managed_by?(current_user) || @folder.visible?(current_user))
        respond_to do |format|
          format.json { access_denied }
        end
      end
    end

    def validate_groups
      params[nscname][:group_folder_attributes] ||= {}
      group_ids = params[nscname][:group_folder_attributes][:group_ids] || []
      unless group_ids.blank?
        group_ids = current_account.groups_from_cache.each_with_object([]) { |group, map| map << group.id if group_ids.include?(group.id.to_s) }
      end
      params[nscname][:group_folder_attributes][:group_ids] = group_ids.presence || []
      params[nscname][:group_folder_attributes][:department_ids] = params[nscname][:group_folder_attributes][:requester_group_ids] = []
    end

    def validate_requester_groups
      params[nscname][:group_folder_attributes] ||= {}
      requester_group_ids = params[nscname][:group_folder_attributes][:requester_group_ids] || []
      group_ids = current_account.requester_groups.where("id in (?)",requester_group_ids).pluck(:id) unless requester_group_ids.blank?
      params[nscname][:group_folder_attributes][:requester_group_ids] = group_ids.presence || []
      params[nscname][:group_folder_attributes][:group_ids] = params[nscname][:group_folder_attributes][:department_ids] = []
    end

  def validate_workspaces
    params[nscname][:group_folder_attributes] ||= {}
    workspace_ids = params[nscname][:group_folder_attributes][:workspace_ids] || []
    workspaces = current_account.workspaces.where("display_id in (?)", workspace_ids).pluck(:display_id) if workspace_ids.present?
    params[nscname][:group_folder_attributes][:workspace_ids] = workspaces.presence || []
    params[nscname][:group_folder_attributes][:group_ids] = params[nscname][:group_folder_attributes][:department_ids] = []
  end

    def set_access_type
      if params[nscname][:group_folder_attributes]
        params[nscname][:group_folder_attributes].merge!(access_type: 
          Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[params[nscname]["group_folder_attributes"].keys.first.chomp("_ids").pluralize.to_sym])
      end
    end

    #method names - departments_visibility?, groups_visibility?, requester_groups_visibility?
    [:departments, :groups, :requester_groups, :workspaces].each do |method|
      define_method "#{method}_visibility?" do
        params[nscname][:visibility].to_i == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[method]
      end
    end

    def eager_load_articles
      { articles: [:attachments, {user: :avatar}, {last_modified_user: :avatar}] }
    end

    def validate_managing_group_attributes
      if params[nscname][:managing_group_folder_attributes]
        group_ids = params[nscname][:managing_group_folder_attributes][:group_ids]
        unless group_ids.blank? || group_ids.include?("-1")
          group_ids = current_account.groups_from_cache.each_with_object([]) { |group, map| map << group.id if group_ids.include?(group.id.to_s) }
          params[nscname][:managing_group_folder_attributes][:group_ids] = group_ids
        else
          params[nscname][:managing_group_folder_attributes].delete(:group_ids)
          params[nscname][:managing_group_folder_attributes] = { _destroy: true }
        end
      end
    end

end
