class AuditLog::Transformers::Group < AuditLog::Transformers::Base

  def transform_description
    @group = @entry[:content][:properties] || {}
    humanize_state_changes(@action,@entry[:content][:changes])
  end

  private

  def t(key, options = {})
    I18n.t("audit_log.group.description.#{key}", **options)
  end

  def check_for_blank(value)
    (value.blank? ? "---".freeze : value)
  end

  ASSIGNTIME_HASH = ::Group::ASSIGNTIME.to_h

  def humanize_state_changes(action, changes)
    case action.to_sym
    when :create
      state_changes_text(:create, changes)
    when :delete
      Array.wrap(t('deletion', { group_name: @group[:name] }))
    when :destroy
      if(changes.key?(:approvals))
        state_changes_text(:destroy, changes)
      else
        Array.wrap(t('deletion', { group_name: @group[:name] }))
      end
    when :update
      state_changes_text(:update, changes)
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def state_changes_text(action, changes)
    humanized_changes = []
    changes&.map do |attribute, state_change|
      case attribute
        when :name
          humanized_changes << t("name_#{action}", { group_old_name: state_change[0], group_new_name: state_change[1] })
        when :restricted
          key = state_change[1] ? 'group_marked_restricted' : 'group_marked_unrestricted'
          humanized_changes << t(key)
        when :approval_required
          key = state_change[1] ? 'enabled_approval_restricted_group' : 'disabled_approval_restricted_group'
          humanized_changes << t(key)
        when :description
          state_change[0] = check_for_blank(state_change[0])
          state_change[1] = check_for_blank(state_change[1])
          humanized_changes << t("description_#{action}", { group_old_description: state_change[0], group_new_description: state_change[1] })
        when :business_function
          state_change[0] = check_for_blank(Group::BUSINESS_FUNCTION_VALUES[state_change[0]&.to_sym])
          state_change[1] = check_for_blank(Group::BUSINESS_FUNCTION_VALUES[state_change[1]&.to_sym])
          humanized_changes << t("business_function_#{action}", { group_old_business_function: state_change[0], group_new_business_function: state_change[1] })
        when :auto_ticket_assign
          humanized_changes << t("auto_ticket_assign_#{action}", { group_old_auto_ticket_assign: state_change[0], group_new_auto_ticket_assign: state_change[1] })
        when :unassigned_for
          state_change[0] = ASSIGNTIME_HASH.key(state_change[0]) ? I18n.t("group.assigntime.#{ASSIGNTIME_HASH.key(state_change[0])}") : "---"
          state_change[1] = I18n.t("group.assigntime.#{ASSIGNTIME_HASH.key(state_change[1])}")
          humanized_changes << t("unassigned_for_#{action}", { group_old_unassigned_for: state_change[0], group_new_unassigned_for: state_change[1] })
        when :observer_notification
          humanized_changes << t("observer_notification_#{action}", { group_old_observer_notification: state_change[0], group_new_observer_notification: state_change[1] })
        when :agents
          if state_change[:add].is_a?(Array)
            state_change[:add].map do |agent|
              if agent[:leader] == true
                humanized_changes << t('marked_group_leader', { agent_email: agent[:email] })
              end
              humanized_changes << t('agent_association', { agent_name: agent[:name], agent_email: agent[:email], group_name: @group[:name] })
            end
          end
          if state_change[:update].is_a?(Array)
            state_change[:update].map do |agent|
              from, to = (agent.key?(:observer) && agent[:observer][1] == true) ? [I18n.t("agent.member_scope") , I18n.t("agent.observer_scope")] : [I18n.t("agent.observer_scope") , I18n.t("agent.member_scope")]
              humanized_changes << t('group_modification', { agent_name: agent[:name],
                                                             agent_email: agent[:email],
                                                             group_name: @group[:name],
                                                             from: from,
                                                             to: to
              })
              next unless agent[:leader]
              key = (agent.key?(:leader) && agent[:leader][1] == true) ? 'marked_group_leader' : 'unmarked_group_leader'
              humanized_changes << t(key, {  agent_email: agent[:email] })
            end
          end
          if state_change[:remove].is_a?(Array)
            state_change[:remove].map do |agent|
              if agent[:leader] == true
                humanized_changes << t('unmarked_group_leader', { agent_email: agent[:email] })
              end
              humanized_changes << t('agent_disassociation', { agent_name: agent[:name], agent_email: agent[:email], group_name: @group[:name] })
            end
          end
        when :approvals
          return unless Account.current.secret_groups_enabled?
          actionable_name = ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[state_change[:actionable_method]]
          approval_status = state_change.dig(:approval_status)[1]
          approval_status_name = ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[approval_status]
          requested_for, approver = state_change.dig(:requested_for), state_change.dig(:approver)
          humanized_changes << t("#{actionable_name}_#{approval_status_name(approval_status)}", { 'approver_name': approver[:name], 'approver_email': approver[:email], 'requested_for_name': requested_for&.dig(:name), 'requested_for_email': requested_for&.dig(:email), 'approval_action': approval_status_name })
      end
    end
    humanized_changes.compact
  end

  def approval_status_name(approval_status)
    case approval_status
    when *ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN.values_at(:approved, :rejected)
      'approved_rejected'
    when *ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN.values_at(:cancelled)
      'withdrawn'
    when *ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN.values_at(:requested)
      'requested'
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity
end
