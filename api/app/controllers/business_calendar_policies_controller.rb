# frozen_string_literal: true
class BusinessCalendarPoliciesController < ApiApplicationController
  include ReorderUtilityConcern
  include BusinessRules::FilterComponentHelper
  include Helpdesk::Utils::LocaleMethods

  before_action :set_locale, only: [:filter_component_source_data]
  before_action :initialize_mod, only: [:filter_component_source_data]
  before_action :load_meta_data, only: [:show]
  before_action :validate_item, only: [:create, :update]
  skip_before_action :load_object, only: [:reorder, :filter_component_source_data]
  around_replica_for(actions: %i[index show])

  META_FIELDS = %w[department_id email].freeze

  def index
    super
    render_bc_policy(200, @items, :private_api, index_meta_data)
  end

  def create
    @item.position = scoper.maximum(:position).to_i + 1
    @item.save ? render_bc_policy(201) : render_custom_errors
  end

  def show
    render_bc_policy(200, @item, :private_api, @meta_data)
  end

  def update
    @item.update(params[cname]) ? render_bc_policy : render_custom_errors
  end

  private

  def index_meta_data # used in index action, and needed for pagination in UI.
    {
      meta: {}.tap do |meta|
        meta[:total_entries] = scoper.count if params[:total_entries].present?
        meta[:has_next] = response.headers['Link'].present?
      end
    }
  end

  def get_fields_by_module(module_name)
    case module_name.to_sym
    when :requester
      fetch_contact_fields
    when :workspace
      fetch_workspace_fields
    else
      Workspace.current.send(filter_comp_scope(module_name))
    end
  end

  def filter_comp_scope(module_name)
    case module_name
    when 'ticket'
      :active_ticket_fields_from_cache
    when 'change', 'problem'
      :"#{module_name}_fields_from_cache"
    else
      raise ArgumentError, "Invalid module name #{module_name}"
    end
  end

  def fetch_meta_fields
    return super if @item.ticket?
    super.push('owner_id') # executes only for change and problem module.
  end

  def initialize_mod
    @modules = params[:modules]
    add_msp_modules(@modules)
    @label_hash = {}
    @modules.each { |mod| @label_hash[mod] = CustomTranslate.by_strategy("itil.field_template.#{mod}_fields") }
    @top_level_catalog_choices = Account.current.service_catalog_enabled?
  end

  def render_bc_policy(status = 200, item = @item, view = :private_api, meta = {})
    render_view(blueprint, item, status, { view: view, root: index? ? controller_name : cname }.merge(meta))
  end

  def validate_params
    validation = BusinessCalendarPolicyValidation.new(params.to_h) # action_controller params will not respond to length to check custom length validation.
    render_custom_errors(validation, true) if validation.invalid?
  end

  def validate_item
    delegator = BusinessCalendarPolicyDelegator.new(@item, { scoper: scoper })
    render_errors(delegator.errors, delegator.error_options) unless delegator.valid?(action)
  end

  def accessible_permit_keys
    [:module_type, :name, :description, :business_calendar_id, data: [conditions: [:all, :any]]]
  end

  def scoper
    global_ws_index? ? Account.current.global_workspace_from_cache.send(scope).by_module_type(module_type) : Workspace.current.send(scope).by_module_type(module_type) # both workspace/account handled in workspace.current. Returns both global and workspace specific policies.
  end

  def scope # we need to create with workspace_id in case of create.
    :ws_business_calendar_policies
  end

  def reorder_scoper
    scoper
  end

  # used in reorder utility.
  def permit_fields
    [:module_type, reorderlist: {}]
  end

  def module_type # module_type won't be present in cname in case of index.
    @module_type ||= params[:module_type]&.to_sym
  end

  def blueprint
    BusinessCalendarPolicyBlueprint
  end

  def feature_name
    :multiple_business_hours
  end

  def self.wrap_params
    [:business_calendar_policy, exclude: [], format: [:json]]
  end

  def validate_filter_params
    additional_fields = [:module_type, :total_entries, :workspace_id, :view]
    super(additional_fields)
  end

  def global_ws_index?
    defined?(@global_ws_index) ? @global_ws_index : @global_ws_index = (action == :index && params[:view] == 'global' && request.path == business_hour_policies_path)
  end

  def admin_module
    true
  end

  wrap_parameters(*wrap_params)
end
