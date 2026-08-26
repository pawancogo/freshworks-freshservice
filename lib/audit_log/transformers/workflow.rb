# frozen_string_literal: true
class AuditLog::Transformers::Workflow < AuditLog::Transformers::Base
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
  include ActivitiesLog::Transformers::Modules::SubflowNodesTransformer
  include ActivitiesLog::Transformers::Modules::LoopBlockNodesTransformer
  include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer
  include ActivitiesLog::Transformers::Modules::EventNodesTransformer
  include ActivitiesLog::Transformers::Modules::ActionNodesTransformer
  include ActivitiesLog::Transformers::Modules::ParserNodeTransformer
  include ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer
  include ActivitiesLog::Transformers::Modules::TimerNodeTransformer
  include ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer
  include ActivitiesLog::Transformers::Modules::OrchestrationNodeTransformer
  include ActivitiesLog::Transformers::Modules::ReaderNodeTransformer

  attr_accessor :humanized_changes

  def transform
    return if skip_transform_audit_log?
    content = @entry[:content] || {}
    properties = content[:properties] || {}
    {
        time: formated_date(Time.zone.at(@entry[:timestamp].to_i / 1000.0), {include_year: true}),
        actor_type: @entry[:actor][:type].to_i,
        actor_id: @entry[:actor][:id],
        actor_name: fill_system(@actor[:id], properties, true),
        object_type: object_type(content),
        object_id: properties[:id],
        object_name: object_name(properties),
        action: action_name,
        ip_address: ip_address(properties),
        view_log: view_log,
        changes: transform_description,
        color_flag: get_color,
        workspace: workspace_obj(properties),
        is_object_linkable: object_linkable?,
        freshworks_support_label: freshworks_support_label
    }
  end

  private

  # This method skips the transformation of audit log entries when there are no changes.
  # It will be removed in the future once the old entries expire.
  def skip_transform_audit_log?
    changes = @entry.dig(:content, :changes)
    return true if changes.is_a?(Hash) && changes.keys == [:target_type] # send_approval_mail format unification via UI triggers dummy entry to hypertrail

    @entry.dig(:content, :type) == "workflow" &&
      @entry.dig(:content, :properties, :node_type) == "event" &&
      @entry.dig(:content, :changes).to_a.empty?
  end

  def initialize(entry, options = {})
    super(entry, options)
    @humanized_changes = []
    @action = @entry[:action]
    @flow_type = (@entry[:content][:properties][:workflow_type] == Workflow::TYPES[:subflow]) ? 'subflow' : 'workflow'
  end

  def view_log
    @entry[:content][:changes].delete(:view_log).present?
  end

  def transform_description
    @workflow = @entry[:content][:properties] || {}
    node_type = @entry.dig(:content, :properties, :node_type)
    return if node_type.to_s == 'reader' && !Account.current.er_wf_reader_audit_log?
    return get_node_changes(@entry, node_type) if node_type.present?
    humanize_state_changes(@entry[:content][:changes])
  end

  def get_node_changes(changes, node_type)
    node_change = send("workflow_#{node_type}_update", changes) rescue {}
    @humanized_changes = []
    @humanized_changes << get_title('update.title')
    @humanized_changes << node_change[:content]
    @humanized_changes << node_change[:sub_contents]
    @humanized_changes.flatten.compact
  end

  def workflow_type
    t("#{@workflow[:module_type]}_workflow").parameterize('_').gsub('workflow', 'automators')
  end

  def object_type(content)
    module_type = @entry[:content][:properties][:module_type]
    "#{module_type}_#{@flow_type}"
  end

  def get_color
    return 'delete' if @action.eql? 'destroy'.freeze
    return 'create' if @entry[:content][:properties][:first_workflow]
    @action
  end

  def action_name
    return I18n.t('audit_log.transformer.action_type.delete') if @entry[:content][:changes][:deleted].present? && @entry[:content][:changes][:deleted][1]
    @entry[:content][:properties][:first_workflow] ? I18n.t('audit_log.transformer.action_type.create') : I18n.t("audit_log.transformer.action_type.#{@action}")
  end

  private

  def t(key, options = {})
    I18n.t("audit_log.workflow.#{key}", **options)
  end

  def humanize_state_changes(changes)
    case @action.to_sym
    when :update
      if changes[:deleted] && changes[:deleted][1]
        @humanized_changes << t('update.trashed', {automator_type: t("update.#{@flow_type}")})
        name_desc_changes(changes)
        status_change(changes) if changes.dig(:status, 1)
        @action = 'destroy'
        return @humanized_changes.compact
      end
      return [get_title('update.title')] if changes.blank?
      @humanized_changes << get_title('update.title') unless changes[:status].present? || changes[:position].present? || changes[:deleted].present?
      update_changes(changes)
    when :destroy
      @humanized_changes << get_title('permanent_delete')
    end
    @humanized_changes.compact
  end

  def name_desc_changes(changes)
    @humanized_changes << get_value(:name, changes.dig(:name, 0), changes.dig(:name, 1)) if changes[:name].present? && !changes.dig(:name, 0).blank?
    @humanized_changes << get_value(:description, changes.dig(:description, 0), changes.dig(:description, 1)) if !changes.dig(:description, 0).blank? || !changes.dig(:description, 1).blank?
  end

  def get_asset_type(changes)
    @humanized_changes << get_value(:asset_type, changes.dig(:asset_type, 0), changes.dig(:asset_type, 1)) if @workflow[:module_type].eql?('configitem') && changes.dig(:asset_type).present?
  end

  def get_task_parent(changes)
    @humanized_changes << get_value(:task_parent, nil, changes.dig(:task_parent)) if @workflow[:module_type].eql?('ittask') && changes[:task_parent].present?
  end

  def update_changes(changes)
    status_change(changes) if changes.dig(:status, 1) || @workflow[:first_workflow]
    name_desc_changes(changes) unless @workflow[:first_workflow] || changes.dig(:status, 1).eql?('inactive')
    @humanized_changes << get_title(:position, changes) if changes.dig(:position, 0) && changes.dig(:position, 1)
    get_asset_type(changes)
    deleted_changes(changes) if changes[:deleted].present?
  end

  def get_title(title, changes = {})
    sandbox = @entry.dig(:content, :properties, :sandbox_sync) ? t('sandbox') : ''
    if title.eql?(:position)
      options = {"old_#{title}":  changes.dig(title, 0), "new_#{title}": changes.dig(title, 1), sandbox: sandbox}
      t("update.#{title}", options)
    else
      t(title, {sandbox: sandbox, automator_type: t("update.#{@flow_type}")})
    end
  end

  def get_activated_based_on_wf_type
    return 'update.published' if @flow_type == 'subflow'
    'update.activated'
  end

  def status_change(changes)
    if @workflow[:first_workflow]
      @humanized_changes << get_title(get_activated_based_on_wf_type)
      @humanized_changes << get_value(:description, nil, @entry[:content][:properties][:description]) unless @entry[:content][:properties][:description].blank?
      get_task_parent(changes)
    else
      @humanized_changes << (changes[:status][1].eql?('active') ? get_title(get_activated_based_on_wf_type) : get_title('update.deactivated'))
    end
  end

  def deleted_changes(changes)
    @humanized_changes << (changes[:deleted][1].to_s.to_bool ? t('update.trashed', {automator_type: t("update.#{@flow_type}")}) : t('update.restored', {automator_type: t("update.#{@flow_type}")}))
  end

  def get_value(key, old_val, new_val)
    if old_val.blank?
      options = {"#{key}": new_val}
      t("create.#{key}", options)
    else
      options = {"automator_type": t("update.#{@flow_type}"), "old_#{key}": old_val, "new_#{key}": (new_val.presence || I18n.t('none'))}
      t("update.#{key}", options)
    end
  end
end
