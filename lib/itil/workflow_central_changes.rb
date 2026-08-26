# frozen_string_literal: true
module Itil::WorkflowCentralChanges
  attr_accessor :frontend_positions

  REMOVE_FIELDS = [:account_id, :created_at, :updated_at, :id, :last_updated_user_id, :module_id, :additional_config]

  def collect_model_changes_v2
    super()
    modify_payload
  end

  def additional_properties(central_changes)
    central_changes[:task_parent] = Va::TaskWfAutomationDefinition::TASK_PARENT[additional_config[:task_parent_id]].to_s.capitalize.pluralize if module_type.eql?('ittask')
    central_changes[:asset_type] = [nil, check_type(additional_config[:asset_type_id])] if module_type.eql?('configitem')
  end

  def modify_payload
    @central_changes = @central_changes.slice!(*(REMOVE_FIELDS))
    get_humanize_changes(:status) if @central_changes[:status].present?
    @central_changes[:position] = frontend_positions if @central_changes.key?(:position) && frontend_positions.present? # position from ui perspective
    asset_type = get_asset_type(@model_changes)
    @central_changes[:asset_type] = asset_type unless asset_type.blank?
    additional_properties(@central_changes) if first_workflow
    @central_changes[:view_log] = true if @central_changes.blank? || ((@model_changes.dig(:status, 0) == Workflow::STATES[:draft] || @model_changes.dig(:status, 0).nil?) && @model_changes.dig(:status, 1) == Workflow::STATES[:active])
    @central_changes.deep_symbolize_keys!
  end

  def get_humanize_changes(key)
    [0, 1].each do |position|
      value = @central_changes.dig(key, position)
      @central_changes[key][position] = Workflow::STATES_INVERTED[value].to_s if value
    end
  end

  def push_to_central_v2?
    return false if loop_block?
    @model_changes.present? || transaction_include_any_action?([:destroy])
  end

  def get_asset_type(changes)
    return unless module_type.eql?('configitem')
    old_key = changes.dig(:additional_config, 0, 'asset_type_id')
    new_key = changes.dig(:additional_config, 1, 'asset_type_id')
    [check_type(old_key), check_type(new_key)] unless old_key.eql?(new_key)
  end

  def check_type(asset_type_id)
    (asset_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID) ? I18n.t('cmdb.items.filters.default.all_assets') : account.ci_types.find(asset_type_id).label unless asset_type_id.blank?
  end

  # To capture task and asset type on activation
  def first_workflow
    @model_changes.present? ? (@model_changes.dig(:status, 0) == Workflow::STATES[:draft] && @model_changes.dig(:status, 1) == Workflow::STATES[:active] && status.eql?(Workflow::STATES[:active]) && @model_changes.dig(:position, 0).nil? && parent_id.nil?) : false
  end

  def disable_case
    @model_changes && @model_changes.dig(:status, 0) == Workflow::STATES[:active] && @model_changes.dig(:status, 1) == Workflow::STATES[:inactive]
  end

  # Sandbox Sync related callbacks starts here
  def sandbox_create?
    @model_changes && @model_changes.dig(:status, 1) == Workflow::STATES[:active] && (@model_changes.dig(:status, 0).nil? || @model_changes.dig(:status, 0) == Workflow::STATES[:draft]) && parent_id.nil?
  end

  def workflow_inactive_or_archived?
    @model_changes && (@model_changes.dig(:status, 0).nil? || @model_changes.dig(:status, 0) == Workflow::STATES[:draft]) && ([Workflow::STATES[:inactive], Workflow::STATES[:archive]].include?@model_changes.dig(:status, 1))
  end

  def trigger_sb_central_changes(operation)
    begin
      inactive_or_archived = workflow_inactive_or_archived? unless operation.eql?(:deleted)
      return unless push_to_central_v2? || inactive_or_archived
      if inactive_or_archived
        # if a workflow is moved from draft to (inactive, archive) then there will be active status in between, so logging changes for active status
        new_status = @model_changes.dig(:status, 1)
        @model_changes[:status][1] = Workflow::STATES[:active]
        params = collect_properties_v2
        params[:central_properties][:name] = @model_changes.delete(:name)[0] if new_status == Workflow::STATES[:archive]# change the wf name in properties, if the workflow is archived
        modify_payload_and_push_to_central(operation, params)
        return if new_status == Workflow::STATES[:archive]
        @model_changes[:status][1] = new_status
        # Platforms will ignore (Considering as duplicate) if the event_uuid is not unique. So, generating a new uuid
        generate_event_id
      end
      params = collect_properties_v2
      modify_payload_and_push_to_central(operation, params)
    rescue => e
      NewRelic::Agent.notice_error(e, {account_id: Account.current&.id, message: "error in workflow sandbox audit log - #{e.message}"})
    end
  end

  def modify_payload_and_push_to_central(operation, params)
    if operation.eql?(:deleted)
      params[:central_properties][:first_workflow] = false
      params[:central_operation] = 'destroy'
      params[:payload_type] = "#{central_v2_target}_destroy"
    else
      params[:central_properties][:first_workflow] = sandbox_create?
      @central_changes = @model_changes.clone.symbolize_keys
      remove_description_from_changes if parent_id.present?
      params[:central_changes][:model_changes] = modify_payload
    end
    params[:central_properties][:sandbox_sync] = true
    push_to_central_v2(params)
  end

  def remove_description_from_changes
    parent_workflow = account.workflows.find_by(id: parent_id)
    @central_changes.delete(:description) if parent_workflow&.description.eql?(@central_changes.dig(:description, 1))
  end
  # Sandbox Sync related callbacks ends here
end
