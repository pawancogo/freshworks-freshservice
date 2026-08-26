# frozen_string_literal: true
module Itil
  module ItilFilterConcern
    extend ActiveSupport::Concern
    include FilterHelperMethods

    included do
      around_replica_for(actions: %i[index show])
      before_action :load_itil_filters, only: :index
      before_action :check_visibility, only: [:show, :star, :unstar]
      before_action :check_user_permission, only: [:update, :destroy]
      before_action :process_update_filter, only: :update
    end

    def index
      render '/response'
    end

    def show
      load_response_data
      render '/response'
    end

    def create
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def update
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def star
      ids = current_user.send(starred_itil_filter)
      save_starred_filter(ids) unless ids.include?(@item[:id])
      @response_data = {  "#{starred_itil_filter}": current_user.send(starred_itil_filter) }
      render '/response'
    end

    def unstar
      ids = current_user.send(starred_itil_filter)
      if ids.include?(@item[:id])
        ids.delete(@item[:id])
        save_starred_filter(ids)
      end
      @response_data = {  "#{starred_itil_filter}": current_user.send(starred_itil_filter) }
      render '/response'
    end

    private

    def default_filter_class
      "#{itil_mod_name}::Filter".constantize
    end

    def starred_itil_filter
      "starred_#{itil_mod_name.downcase}_filters"
    end

    def save_starred_filter(ids)
      updated_ids = (current_action?('star') ? ids << @item[:id] : ids) & (scoper.ids + default_filter_class.default_views.map { |df| df[:id] })
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_itil_filter.to_sym => updated_ids }))
    end

    def validate_url_params
      params.permit(*ApiConstants::DEFAULT_PARAMS, *Itil::ItilFilterConstants::UNSAVED_FILTER)
    end

    def validate_params
      params[cname][:query_hash] = '[]' if params[cname][:query_hash].blank?
      verify_permitted_filter
      itil_filter = Itil::CustomItilFilterValidation.new(params[cname].merge(module_type: itil_mod_name))
      render_custom_errors(itil_filter, true) unless itil_filter.valid?(action)
    end

    def verify_permitted_filter
      permitted_fields = Itil::ItilFilterConstants.permitted_fields
      permitted_fields |= Itil::ItilFilterConstants::WORKSPACE_FIELD
      permitted_fields |= Itil::ItilFilterConstants::FILTER_V2_FIELDS if filters_v2?
      params[cname] = params[cname].permit(permitted_fields)
    end

    def sanitize_params
      if params[cname].key?(:visibility) # as update filter case visibility is optional
        visibility = params[cname].delete(:visibility)
        group_id = params[cname].delete(:group_id)
        unless privilege?(:manage_agents)
          visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
          group_id = nil
        end
        params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
      end
      params[cname][:query_hash] = nil if params[cname][:advanced_query_hash].present?
      ParamsHelper.assign_and_clean_params({ name: :filter_name, query_hash: :data_hash, advanced_query_hash: :advanced_data_hash, order_by: :wf_order, order_type: :wf_order_type, per_page: :wf_per_page}, params[cname])
    end

    def build_object
      set_model_query_hash
      @item = filter_class.deserialize_from_params(params[cname])
      @item.workspace_id = params[cname][:workspace_id]
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
    end

    def set_model_query_hash
      params[cname][:wf_model] = "Itil::#{itil_mod_name}".constantize
      (params[cname][:advanced_data_hash].present? && filters_v2?) ? set_adv_data_hash : set_basic_data_hash
    end

    def set_adv_data_hash
      params[cname][:advanced_data_hash] = query_hash_class.new(params[cname][:advanced_data_hash], current_context, true).to_system_format
    end

    def set_basic_data_hash
      params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format unless params[cname][:data_hash] == '[]'
    end

    # Overrided in controllers
    def filters_v2?
      false
    end

    def process_update_filter
      set_model_query_hash
      @item.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
      end

    def load_object
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def load_itil_filters
      default_filters = default_filter_class.default_views
      custom_filters = get_custom_filters
      editable_views, _uneditable_views = split_views(custom_filters)
      @response_data = { "#{filter_name.to_sym}": default_filters + custom_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
    end

    def get_custom_filters
      scoper.my_filters(current_user, "#{itil_mod_name.downcase}").map { |filter| build_custom_view(filter) }
    end

    def build_custom_view(filter)
      custom_view = { id: filter.id, name: CGI.unescapeHTML(filter.name), user_id: filter.accessible.user_id, default: false }
      custom_view[:advanced] = filter.data[:advanced_data_hash].present? if filters_v2?
      custom_view
    end

    def check_user_permission
      access_denied unless @item.is_a?(filter_class) && (@item.accessible.user_id == current_user.id || privilege?(:manage_agents))
    end

    def check_visibility
      return unless @item.is_a?(filter_class)
      access_denied unless @item.has_permission?(current_user)
    end

    def transform_single_response(item)
      return item unless item[:query_hash] || item[:advanced_query_hash]
      # transform query hash/advanced query hash to a presentable form
      query_hash_key = item[:advanced_query_hash].present? ? :advanced_query_hash : :query_hash
      transform_queries(item, query_hash_key)
      item[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] if Workspace.single_workspace_mode && item[:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
      item
    end

    # Required for first time transition from Legacy to Ember for retaining unsaved filter if any.
    def unsaved_filter_meta
      cached_filter_data = get_cached_filters
      return nil if cached_filter_data.blank?
      cached_filter_data.symbolize_keys!
      result_hash = query_hash_class.new(JSON.parse(cached_filter_data[:data_hash]) || [], current_context).to_json
      blueprint.render_as_hash(cached_filter_data, view: :unsaved_filter, query_hash: result_hash[:query_hash], hash_meta: result_hash[:meta])
    end

    def required_attributes
      return @item if spam_or_deleted_filter?
      blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view))
    end

    def load_response_data
      @response_data = { root_key => transform_single_response(required_attributes) }
      @response_data[:meta] = { unsaved_filter: unsaved_filter_meta } if params[:unsaved_filter]
    end

    def validatable_workspace_id
      # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
      (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
    end
  end
end
