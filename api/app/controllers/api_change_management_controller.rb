# frozen_string_literal: true

class ApiChangeManagementController < ApiApplicationController
  include ChangeManagementValidationConcern
  include ApiChangeManagementHelper
  include DefaultLocaleConcern

  before_action :validate_params, only: [:create_draft, :update_draft, :draft_and_publish, :publish_draft, :matching_lifecycle_info]

  def index
    @items = scoper.where("status != #{StateMachine::StateFlow::STATES[:archive]}")
    disabled_types = Itil::ChangeTypeUtils.disabled_type_ids
    @items.map do |item|
       item.status = -1 if item.status != StateMachine::StateFlow::STATES[:draft] &&
           item.condition_data.first["name"] == "change_type" && item.condition_data.first["value"].in?(disabled_types)
    end
    render_view(StateMachine::StateFlowBlueprint, @items, 200, {view: :private_api_index, root: :state_flows})
  end

  def show
    @item = scoper.includes(:state_transitions).find_by(id: params[:id])
    disabled_types = Itil::ChangeTypeUtils.disabled_type_ids
    @item.status = -1 if @item.condition_data.first["name"] == "change_type" && @item.condition_data.first["value"].in?(disabled_types)
    render_view(StateMachine::StateFlowBlueprint, @item, 200, { view: :private_api_show, root: :state_flow, ember_source: params[:include]&.include?('state_info') })
  end

  def update_properties
    begin
      item = scoper.find(params[:id])
      item.description = params[:description]
      item.save!
      @response_data = {response: "success"}
      render "/response"
    rescue => e
      render_request_error(:opertion_failure, 500)
    end
  end

  def matching_lifecycle
    options = { view: :private_api_show_detail, root: :state_flow }
    if matching_lifecycle_info?
      criteria = { change_type: params[:change_type].to_i }
      options[:ember_source] = true
    else
      criteria = params[cname][:criteria]
    end
    query = construct_matching_lifecycle_sql(criteria)
    @item = StateMachine::StateFlow.find_by_sql(query).first
    render_view(StateMachine::StateFlowBlueprint, @item, :ok, options) and return if @item.present?
    @response_data = {state_flow: {}}
    render '/response'
  end
  alias_method :matching_lifecycle_info, :matching_lifecycle

  def create_draft
    create_draft_copy
    render_view(StateMachine::StateFlowBlueprint, @item, 200, {view: :private_api_show, root: :state_flow})
  end

  def update_draft
    save_draft
    render_view(StateMachine::StateFlowBlueprint, @item, 200, {view: :private_api_show, root: :state_flow})
  end

  def status_list
    status_list = Itil::Status.itil_status_names_as_hash_from_cache(current_account, "change", Workspace.current)
    @response_data = {status: status_list}
    render "/response"
  end

  def used_status_list
    status_used = Set.new
    ws_ids = current_account.workspaces_from_cache.map(&:display_id)
    current_account.stateflows.where(workspace_id: ws_ids).select(:state_list).each { |l| status_used.merge(l.state_list) }
    @response_data = {used_status_list: status_used}
    render "/response"
  end

  def pending_changes
    count = pending_changes_list(@item).count
    @response_data = { pending_changes_count: count, pending_state_list: @pending_status.uniq!}
    render "/response"
  end
  
  def toggle_state
    @item.toggle!
    render_view(StateMachine::StateFlowBlueprint, @item, 200, {view: :private_api_index, root: :state_flow})
  end

  def draft_and_publish
    ActiveRecord::Base.transaction do
      create_draft_copy
      trigger_publish
    end
    render_view(StateMachine::StateFlowBlueprint, @item, 200, {view: :private_api_index, root: :state_flow})
  end

  def publish_draft
    ActiveRecord::Base.transaction do
      save_draft
      trigger_publish
    end
    render_view(StateMachine::StateFlowBlueprint, @item, 200, {view: :private_api_index, root: :state_flow})
  end

  def get_fields_data
    # custom field data.
    fields_data = Workspace.current.change_fields_from_cache.each_with_object({}) do |field, hash|
      if field.field_type.match(/default/)
          hash[:default_fields] ||= []
          hash[:default_fields] << {
            :name => convert_field_as_internal(field.name),
            :label => field.label,
            :id => field.id,
            :required => field.required,
            :required_for_closure => field.required_for_closure
          }
      else
          hash[:custom_fields] ||= []
          hash[:custom_fields] << {
            :name => field.name,
            :label => field.label,
            :id => field.id,
            :field_type => field.field_type,
            :required => field.required,
            :required_for_closure => field.required_for_closure
          }
      end
    end

    # planning field data.
    planning_fields_data = []
    current_context.change_planning_fields_from_cache.each do |field|
      planning_fields_data << {
        name: field.name,
        label: field.label,
        id: field.lock_field_id
      }
    end
    #approval data
    approval_data = []
    Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG.each do |config_name,config_data|
      approval_data << {
        name: config_name,
        label: I18n.t(config_data[0]),
        id: config_data[1]
      }
    end

    fields_data = fields_data.merge!({planning_fields: planning_fields_data, approval_fields: approval_data})
    @response_data = {fields_data: fields_data}
    render "/response"
  end

	private

    def create_draft_copy
      @item = scoper.new
      @item.status = StateMachine::StateFlow::STATES[:draft]
      @item.parent_id = params[cname][:state_flow][:parent_id]
      save_draft
    end

    def convert_field_as_internal(field_name)
      field_name = "owner" if field_name == "agent"
      field_name +='_id' if ChangeManagementConstants::ENTITY_FIELD_TYPES.include?(field_name)
      field_name
    end

    def validate_params
      if matching_lifecycle_info?
        params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *Itil::ApiItilConstants::CHANGE_TYPE_FIELD, *Itil::ApiItilConstants::WORKSPACE_ID)
        matching_lifecycle = MatchingLifecycleInfoValidation.new(params)
        render_errors(matching_lifecycle.errors, matching_lifecycle.error_options) unless matching_lifecycle.valid?
      else
        params[cname].require(ChangeManagementConstants::REQUIRED_PARAM).permit(*ChangeManagementConstants::PERMITTED_PARAMS)
      end
    end

    def trigger_publish
      @item.status = StateMachine::StateFlow::STATES[:active]
      ActiveRecord::Base.transaction do
        parent_state_flow = scoper.find(params[cname][:state_flow][:parent_id])
        parent_api_name = parent_state_flow.api_name
        parent_state_flow.archive!
        @item.api_name = parent_api_name
        @item.save!
      end
      # add this in audit logs
    end

    def pending_changes_list(state_flow)
      current_account.itil_changes.where("state_flow_id = ? and status in (?)", state_flow.id, pending_state_list(state_flow))
    end

    def pending_state_list(state_flow)
      @pending_status = state_flow.state_transitions.map(&:from_state) - Itil::ChangeConstants::RESOLVED_STATUSES
    end

    def build_state_flow
      state_flow = params[cname][:state_flow]
      @item.assign_attributes(
          :condition_data => state_flow[:condition_data],
          :name => state_flow[:name],
          :description => state_flow[:description],
          :state_list => state_flow[:state_list],
          state_properties: state_flow[:state_properties],
          workspace_id: Workspace.current.try(:display_id)
        )
    end

    def save_draft
      build_state_flow
      added = params[cname][:state_flow][:transitions][:added]
      removed = params[cname][:state_flow][:transitions][:removed]
      @existing_transitions = @item.state_transitions
      begin
        StateMachine::StateFlow.transaction do
          @item.state_transitions << handle_added_transition(added) unless added.nil?
          @item.state_transitions.where({:id => removed}).delete_all unless removed.nil? 
          @item.save!
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.debug "Exception here #{e.message}"
      end
    end
    
    def build_model(hash, obj)
      hash.each do |key, value|
        obj.send("#{key}=", value)
      end
      obj
    end

    def matching_transition(obj)
      return nil if @existing_transitions.nil?
      @existing_transitions.detect{|t| t.from_state == obj[:from_state].to_i && t.to_state == obj[:to_state].to_i}
    end

    def handle_added_transition added
      transition_list = []
      added.each do |state_id, transitions|
        transitions.each do |transition|
          transition[:from_state] = state_id.to_s
          matching = matching_transition(transition)
          if matching
            matching.update_attribute(:entry_criteria, transition[:entry_criteria])
          else
            transition_list << build_model(transition, StateMachine::StateTransition.new)
          end
        end
      end
      transition_list
    end

    def scoper 
      Workspace.current.stateflows.includes(:last_updated_user)
    end

    def retrieve_current_account
      ActsAsTenant.current_tenant = super
    end

  	def feature_name
  		:itil_modules
  	end

    private

    def validate_filter_params
      super(['workspace_id'])
    end

    def admin_module
      true
    end

    def matching_lifecycle_info?
      @matching_lifecycle_info ||= current_action?('matching_lifecycle_info')
    end
end
