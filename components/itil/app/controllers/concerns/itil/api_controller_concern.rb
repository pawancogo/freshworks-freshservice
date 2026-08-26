# frozen_string_literal: true

module Itil::ApiControllerConcern
  extend ActiveSupport::Concern

  included do
    include Itil::ApiControllerMethods
    include EmberCloudFilesHelper
    include Conversations::Email
    include Itil::EmailCommands
    include Itil::TableViewMethods
    include Itil::FreezeChangePlanning
    include Itil::ItilFilterControllerMethods
    include PersonalisedColumnsViewConcern
    include Ticket::QuickUpdatesConcern
    include Helpdesk::Utils::LocaleMethods
    include TpcrHelperMethods
    include Search::V2::AbstractController
    include Itil::SearchMethods
    include ApplicationHelper
    include Itil::ApiTimestampFieldsConcern
    include Workspace::MoveWsHelper

    skip_before_action :initialize_search_parameters

    around_replica_for(actions: %i[index show])
    before_action :validate_filter_params, :sanitize_params_for_ember, only: [:index]
    before_action :validate_move_ws, only: [:move_workspace, :move_ws]
    before_action :load_parent_meta, except: [:form_fields, :api_form_fields]
    before_action :set_locale, if: :set_locale_methods?
    before_action :clear_cached_filters, only: [:index], if: -> { private_index_action? && !count_only? && !ember_custom_cache? && !adjacent_items_only? }
    before_action :load_cached_filters, only: :filtered_index, unless: :custom_search?
    before_action :load_filter, only: [:index, :filtered_index], if: -> { (private_index_action? && !ember_custom_search?) || !custom_search? }
    before_action :cache_filter_params, only: [:filtered_index, :index], if: -> { cache_filter_params? && !adjacent_items_only? }
    before_action :validate_export_params, :sanitize_export_params, :set_date_filter, only: [:export]
    before_action :set_default_filter, only: [:filtered_index, :export], if: -> { current_action?('export') || (current_action?('filtered_index') && custom_search?) }
    before_action :load_personalised_columns, if: -> { current_action?('filtered_index') || private_index_action? }
    before_action :validate_sync, only: :filtered_index
    before_action :sanitize_view_pref_params, only: [:set_view_preference]
    before_action :load_object, except: Itil::ApiItilConstants::ITIL_LOAD_OBJECT_EXCEPT
    before_action :after_load_object, except: Itil::ApiItilConstants::ITIL_AFTER_LOAD_OBJECT_EXCEPT
    before_action :sanitize_params, :permit_params, :map_custom_field_names, :validate_params, :sanitize_miscellaneous_params, only: [:create, :update]
    before_action :build_object, only: :create
    before_action :required_plan_end_cal, :build_body_attributes, only: [:create, :update]
    before_action :validate_url_params, only: :show
    before_action :map_values_to_ids, only: [:create, :update]
    before_action :assign_protected, only: [:create]
    before_action :validate_search_params, only: [:itil_search]
    before_action :initialize_search_parameters, only: [:itil_search]
    before_action :bulk_actions_validation, only: [:delete_forever, :pick_up, :assign_multiple, :delete_multiple, :restore_multiple, :move_ws]
    before_action :itil_validate_move_ws_params, :sanitize_move_ws_params, only: [:move_workspace, :move_ws]
    before_action :assign_multiple_sanitization, only: [:assign_multiple]
    before_action :load_objects_for, only: [:pick_up, :assign_multiple, :delete_multiple, :restore_multiple, :move_ws]
    include TpcrAdjacentItems
  end

  def move_workspace
    @parent_class = cname.capitalize
    @item.assign_attributes(validate_move_ws)
    if @item.save(validate: false)
      render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @item.reload, 200, render_view_params)
    else
      render_custom_errors(@item)
    end
  end

  def fetch_inventory_and_services_count
    @item.cmdb_requests.size
  end

  private

  def itil_validate_move_ws_params
    @custom_form_field_hash = {} # hack needs to be revisit once we support custom fields in move ws.
    verfiy_ws_move_parameters
  end

  def sanitize_move_ws_params
    @custom_form_field_hash = {} # hack needs to be revisit once we support custom fields in move ws.
    params[cname].delete('ids') if current_action?('move_ws')
    sanitize_ws_move_parameters("create_#{cname}s".to_sym, :owner_id, true)
  end

  def validate_move_ws
    permitted_fields = Object.const_get("Itil::ApiItilConstants::#{params[:action].upcase}_FIELDS")
    params[cname] = params.require(cname).permit(*(permitted_fields))
  end

  def custom_search?
    (!params[:list_headers] || params[:unsaved_view])
  end

  def set_locale_methods?
    return false if private_index_action? # Ember private index action
    [:fetch_drop_down_values, :fetch_change_status_values, :filtered_index].include?(params[:action].to_sym) ||
      ([:api_form_fields, :form_fields, :index, :show, :create, :itil_search].include?(params[:action].to_sym) && private_api? &&
        (ticket_related_module? || %w[change problem release].include?(params[:type])))
  end

  def admin_module
    Workspace.multi_workspace_mode? && params[:workspace_id].present? && current_action?('api_form_fields')
  end
end
