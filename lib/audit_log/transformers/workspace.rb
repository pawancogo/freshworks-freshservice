# frozen_string_literal: true
class AuditLog::Transformers::Workspace < AuditLog::Transformers::Base
  attr_accessor :humanized_changes

  def initialize(entry, options = {})
    super(entry, options)
    @humanized_changes = []
    @action = 'destroy' if entry[:content][:properties][:state].eql?(Workspace::WORKSPACE_STATE[:archived])
  end

  def get_color
    return 'delete' if @action.eql? 'destroy'
    @action
  end

  def audit_object_id
    @entry[:content][:properties][:display_id]
  end

  def transform_description
    @workspace = @entry[:content][:properties] || {}
    humanize_state_changes(@action, @entry[:content][:changes])
  end

  def object_name(properties)
    if properties[:state].eql?(Workspace::WORKSPACE_STATE[:archived])
      # :nocov:
      name_change = @entry[:content][:changes][:name] if @entry[:content][:changes]&.key?(:name)
      name_change ? name_change[0] : properties[:name]&.gsub(/_#{properties[:display_id]}$/, '')
      # :nocov:
    else
      properties[:name]
    end
  end

  private

  def object_type(content)
    'workspace'.freeze
  end

  def t(key, options = {})
    I18n.t("audit_log.workspace.#{key}", **options)
  end

  def humanize_state_changes(action, changes)
    case action.to_sym
    when :create
      state_changes_text(:create, changes)
    when :update
      state_changes_text(:update, changes)
    when :destroy
      state_changes_text(:update, changes)
    else
      return
    end
    @humanized_changes.compact
  end

  def state_changes_text(action, changes)
    ( changes || {} ).map do |attribute, state_change|
      case attribute
      when :name
        @humanized_changes << name_changes(action, state_change) unless @workspace[:state].eql?(Workspace::WORKSPACE_STATE[:archived])
      when :description
        @humanized_changes << description_changes(action, state_change)
      when :restricted
        @humanized_changes << (state_change[1] ? t("#{action}.restricted") : t("#{action}.unrestricted"))
      when :state
        @humanized_changes << state_changes(state_change)
      when :workspace_logo
        @humanized_changes << t("#{action}.logo")
      when :approvals
        actionable_name = ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[state_change[:actionable_method]]
        approval_status = state_change.dig(:approval_status)[1]
        approval_status_name = ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[approval_status]
        @action = 'update' if approval_status == ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:approved]
        requested_for, approver = state_change.dig(:requested_for), state_change.dig(:approver)
        @humanized_changes << t("update.#{actionable_name}_#{approval_status_name}", { 'approver_name': approver[:name], 'approver_email': approver[:email], 'requested_for_name': requested_for&.dig(:name), 'requested_for_email': requested_for&.dig(:email) })
      else
        next
      end
    end
  end

  def name_changes(action, state_change)
    state_change[0].blank? ? t("#{action}.name", { name: state_change[1] }) : t("#{action}.name", { old_name: state_change[0], new_name: state_change[1] })
  end

  def description_changes(action, state_change)
    return if state_change[1].blank? && action.to_s.eql?('create')
    state_change[0].blank? ? t('create.description', { description: state_change[1] }) :
      (state_change[1].blank? ? t('update.removed_description', { old_description: state_change[0] }) :
         t("#{action}.description", { old_description: state_change[0], new_description: state_change[1] }))
  end

  def state_changes(state_change)
    case state_change[1]
    when Workspace::WORKSPACE_STATE[:active]
      t('update.state', { name: @workspace[:name] })
    when Workspace::WORKSPACE_STATE[:archived]
      workspace = Workspace.find_by(display_id: audit_object_id)
      name_change = @entry[:content][:changes][:name]
      name = name_change ? name_change[0] : (@workspace[:name]&.gsub(/_#{@workspace[:display_id]}$/, '') || @workspace[:name])
      if workspace.approval_module_mappings&.any?(&:approved?)
        requested_by = workspace.approval_module_mappings.last.approvals&.last&.user
        if requested_by
          @entry[:actor][:name] = requested_by[:last_name].present? ? "#{requested_by[:name]} #{requested_by[:last_name]}" : requested_by[:name]
          @entry[:actor][:id] = requested_by[:id]
        end
        t('delete.name', { name: name })
      else
        t('delete.name', { name: name })
      end
    else
      return
    end
  end
end
