# frozen_string_literal: true

class Problem::ProblemsController < Problem::ApplicationController
  include Itil::ApiControllerConcern
  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Problem::ProblemsHelper
  include Itil::FilterIndexHelperMethods
  include DataVersion::ETag
  include DataVersion::ControllerCaching
  include Itil::ItilQuickActionHelper
  include ::ItilBusinessRuleCore::Concerns::BusinessRulesConcern

  before_action :load_ticket, if: :associate_ticket?, only: [:create]
  before_action :load_tickets, if: :associate_multiple_tickets?, only: [:create]
  skip_before_action :check_privilege, if: -> { [:form_fields, :api_form_fields].include?(action_name.to_sym) }
  before_action :api_set_locale, only: [:api_form_fields, :index, :activities, :update]
  before_action(only: [:create, :update]) do |c|
    c.validate_closure_rules_for_ember @item, params[cname] if ember_source?
  end

  before_action :validate_business_rules_for_bulk_action, only: [:move_ws]

  validate_business_rules preprocessor: ::Problem::Services::BusinessRule::PreProcessor,  if: -> {
    action_name == 'move_workspace' || itsm_problem_br_enabled?
  }, only: %i[create update quick_action move_workspace]

  # render_etag should only be after api_set_locale filter, since ETag is constructed using locale
  render_etag(action_entity_map: { api_form_fields: Itil::ProblemField.name })
  # let other filtes run, this should always be the last filter.
  cached_response(action_entity_map: { api_form_fields: Itil::ProblemField.name })

  private

  def associate_ticket
    Itil::MultiAssociationService.call(base_item: @item, associated_items: @ticket.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link) if @ticket.present?
  end

  def associate_multiple_tickets
    Itil::MultiAssociationService.call(base_item: @item, associated_items: @tickets.map(&:id), associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link) if @tickets.present?
  end

  def associate_multiple_tickets?
    private_api? && params[:ticket_ids].present?
  end

  def load_tickets
    ticket_validator = Itil::MultiAssociationValidation.new(items: params[:ticket_ids], item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], item_column: :display_id, current_user: current_user)
    ticket_validator.valid? ? @tickets = ticket_validator.permitted_items : render_errors({ticket_id: I18n.t('validation.ticket_association.permission')}, {code: :invalid_value})
  end

  def itil_current_filter
    current_filter
  end

  def redis_key
    session_id = session[:session_id]
    ITIL_PROBLEM_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
  end

  def cname
    params[:type].downcase
  end

  def blue_print
    Problem::ProblemBlueprint
  end

  def filter_type
    Itil::Filters::CustomProblemFilter
  end

  def query_hash_class
    Problem::ProblemFilterQueryHash
  end

  def table_name
    "problems"
  end

  def customized_columns
    non_custom_columns
  end

  def default_columns
    ember_view? ? Itil::ApiProblemConstants.default_selected_columns : Itil::ApiItilConstants::PROBLEM_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC
  end

  def default_includes
    private_api? ? %i(itil_module_status) : []
  end

  def problem_associations_count
    @associations_count += @item.list_incidents.visible.size
    @assoc_modules << 'ticket' if @associations_count > 0
    if current_account.ticket_archival?
      count = @item.archived_tickets.exclude_archived_ws.size
      @associations_count += count
      @assoc_modules << 'archived_ticket' if count > 0
    end
    if is_freshrelease_enabled
      count = associated_freshrelease_item_count(@item.display_id, @item.class.name)
      @associations_count += count
      @assoc_modules << 'project' if count > 0
    end
    update_change_associations_count
  end

  def update_change_associations_count
    count = Array(@item.list_changes).size
    return unless count > 0
    @associations_count += count
    @assoc_modules << 'change'
  end

  def fetch_assets_count
    @item.config_items.exclude_archived_ws.size
  end

  def sanitize_view_pref_params
    return super unless ember_view?
    @view_preference = params.delete(:view_preference)&.to_sym
    render_request_error(:bad_request, 400) unless Itil::ApiItilConstants::VIEW_PREFERENCES_EMBER.include? @view_preference
  end

  def render_view_params(problems_meta = {})
    return super unless ember_source?
    blueprint_options = { include: (default_include_params + (problems_meta[:include] || [])).uniq  }
    blueprint_options[:meta] = redirection_meta_for_ember if update?
    super(blueprint_options)
  end

  def initialize_search_parameters
    super
    @klasses            = ['Itil::Problem']
    @search_context     = :problems_for_incident
    @no_render          = true
  end

  def esv2_agent_models
    {
      'problem' => { model: 'Itil::Problem', associations: [ :problem_body, :itil_module_status ] }
    }
  end

  def self.wrap_params
    Itil::ApiItilConstants::PROBLEM_WRAP_PARAMS
  end

  def ember_view?
    return @ember_enabled if defined?(@ember_enabled)
    @ember_enabled = ember_source? && !action.eql?(:filtered_index)
  end

  def br_params
    params_for_br
  end

  def br_workspace_id
    return params[:workspace_id] if Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(action_name.to_sym)

    br_entity.workspace.workspace_condition
  end

  def params_validator
    @itil_validation
  end

  def exclude_unmandated_fields?
    action.in?(%i[create update]) && !@is_valid
  end

  def br_field_mappings
    module_field_mappings
  end

  def params_for_br
    cloned_params = (action == :quick_action) ? convert_quick_assign_params.deep_symbolize_keys : params[cname].deep_dup
    cloned_params[:attachment_ids] = @attachments if @attachments
    cloned_params
  end

  def bulk_action_pre_execution_hook(item, bulk_failed_items_info, br_validate_fields)
    error_present = false
    if item.is_a?(Itil::Problem) && Account.current.itsm_problem_business_rule?
      business_rule_validator = ::ItilBusinessRuleCore::Validator.new(
        context: {
          entity: item,
          params: br_validate_fields,
          current_user: current_user,
          action: :update,
          module_type: :problem,
          private_api: false,
          workspace_id: item.workspace.workspace_condition
        },
        preprocessor_class: ::Problem::Services::BusinessRule::PreProcessor
      )
      problem_br_result = business_rule_validator.validate
      if problem_br_result.errors.present?
        bulk_failed_items_info[:violated_business_rules][:ids] << item.display_id
        error_present = true
      end
    end
    error_present
  end

  def validate_business_rules_for_bulk_action
    @failed_ids = []
    @items.each do |item|
      next if @unprivileged_ids.include?(item.display_id)
      br_params = params_for_br
      business_rule_validator = ::ItilBusinessRuleCore::Validator.new(
        context: {
          entity: item,
          params: br_params,
          current_user: current_user,
          action: :move_ws,
          module_type: :problem,
          private_api: ember_source?,
          workspace_id: params[:workspace_id]
        },
        preprocessor_class: ::Problem::Services::BusinessRule::PreProcessor
      )
      problem_br_result = business_rule_validator.validate
      @failed_ids << item.display_id if problem_br_result.errors.present?
    end
    @items = @items.reject { |item| @failed_ids.include?(item.display_id) }
  end

  def itsm_problem_br_enabled?
    Account.current.itsm_problem_business_rule?
  end

  wrap_parameters(*wrap_params)
end
