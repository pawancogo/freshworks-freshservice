 class GroupDelegator < BaseDelegator
   #attr_accessor :agent_ids

   validate :valid_agent?, if: -> { self[:escalate_to].present? }
   validate :valid_member, if: -> { self[:members].present? || self[:agent_ids].present? }
   validate :valid_observer, if: -> { self[:observers].present? }
   validate :invalid_member_observer_combo, if: -> { (self[:members].present? || self[:agent_ids].present?) && self[:observers].present? }
   validate :valid_business_calendar?, if: -> { self[:business_calendar_id]}
   validate :group_leaders_mandatory?, if: -> { !!self[:restricted] }
   validate :group_leaders_allowed?, if: -> { self[:leaders].present? }
   validate :allow_nullify_of_group_leaders?, if: -> { @group.id && key?(:leaders) && self[:leaders].blank? }
   validate :valid_group_leaders?, if: -> { self[:leaders].present? }
   validate :invalid_member_leader_combo, if: -> { self[:leaders].present? }
   validate :only_group_leader_present?, if: -> { @group.id && (self[:members] || self[:observers] || self[:leaders]) }
   validate :allow_approval_required_attr?, if: -> { key?(:approval_required) }
   validate :validate_pending_approval_request, if: -> { self[:members] || self[:observers] || self[:leaders] }
   validate :validate_pending_disble_approval_request, if: -> { key?(:approval_required) }
   validate :validate_pending_disable_restricted_approval_request, if: -> { key?(:restricted) }
   validate_for_account :validate_new_group_workspace_id, if: -> { self[:workspace_id].present? && @action.eql?(:create) }, mode: :itsm
   validate_for_account :validate_new_group_workspace_id_for_msp, if: -> { self[:workspace_id].present? && @action.eql?(:create) }, mode: :msp
   validate :validate_existing_group_workspace_id, if: -> { self[:workspace_id].present? && @action.eql?(:update) }


   def initialize(params, group, action)
    @group = group
    @action = action
    super(params)
   end

   private

    def valid_agent?
      invalid_user = invalid_users [] << self[:escalate_to]
      errors.add(:escalate_to, :"can't be blank") if invalid_user.present?
    end

    def valid_member
      invalid_members = invalid_users(self[:members].presence || self[:agent_ids].presence)
      if invalid_members.present?
        error_attr = self[:members].present? ? :members : :agent_ids
        errors.add(error_attr, message: :invalid_list, list: invalid_members.join(', '))
      end
    end

    def valid_observer
      invalid_observers = invalid_users(self[:observers])
      if invalid_observers.present?
        errors.add(:observers, message: :invalid_list, list: invalid_observers.join(', '))
      end
    end

    def invalid_member_observer_combo
      mem_obs_intersect = (self[:members].presence || self[:agent_ids].presence) & self[:observers]
      if mem_obs_intersect.present?
        error_attr = self[:members].present? ? :members : :agent_ids
        errors.add(error_attr, message: :invalid_member_observer, list: mem_obs_intersect.join(', '))
      end
    end

    def invalid_users(agent_list)
      allowed_agents = if Account.current.multi_workspace_mode?
        Workspace.find_by(account_id: Account.current.id, display_id: self[:workspace_id] || @group.workspace_id).agents.map(&:user_id)
      else
        Account.current.agents_details_from_cache.map(&:id)
      end
      agent_list - allowed_agents
    end

    def valid_business_calendar?
      workspace_id = self[:workspace_id].presence || @group.workspace_id
      errors.add(:business_hours_id, message: :invalid_business_hours_id, bh_id: self[:business_calendar_id], ws_id: workspace_id ) unless Workspace.find_by(display_id: workspace_id).business_calendar.map(&:id).include?(self[:business_calendar_id])
    end

    def group_leaders_mandatory?
      errors.add(:restricted, :group_leader_mandatory) unless self[:leaders].present? || @group.leaders.present?
    end

    def allow_nullify_of_group_leaders?
      errors.add(:leaders, :group_leader_mandatory) if @group.restricted?
    end

    def group_leaders_allowed?
      return if @group.restricted? || !!self[:restricted]
      errors.add(:leaders, :group_leader_not_allowed)
    end

    def valid_group_leaders?
      return if errors.include?(:leaders)
      invalid_leaders = invalid_users(self[:leaders])
      return unless invalid_leaders.present?
      errors.add(:leaders, message: :invalid_list, list: invalid_leaders.join(', '))
    end

    def invalid_member_leader_combo
      return if errors.include?(:leaders)
      non_mem_obs_leader = self[:leaders] - self[:final_agent_list]
      if @group.id && @group.approval_required?
        non_mem_obs_leader -= @group.approval_module_mappings.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:member_leader_addition]).requested.map(&:actionable_data) unless key?(:members)
        non_mem_obs_leader -= @group.approval_module_mappings.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:observer_leader_addition]).requested.map(&:actionable_data) unless key?(:observers)
      end
      return unless non_mem_obs_leader.present?
      errors.add(:leaders, :non_mem_obs_leader, list: non_mem_obs_leader.join(', '))
    end

    def only_group_leader_present?
      return if !@group.restricted? || (errors.include?(:leaders))
      required_leaders = @group.approval_required? ? self[:existing_leaders] : self[:final_leaders]
      unless (required_leaders & self[:final_leaders]).present?
        missing_users = required_leaders - self[:final_leaders]
        errors.add(:leaders, :only_group_leader_present, list: missing_users.join(', '))
        return
      end
      if !@group.new_record? && @group.approval_required?
        return if (self[:final_agent_list] & self[:existing_leaders]).present?
      else
        return if (self[:final_agent_list] & self[:final_leaders]).present?
      end
      errors.add(:members, :only_group_leader_present, list: self[:final_leaders].join(', '))
    end

    def allow_approval_required_attr?
      return if @group.restricted? || !!self[:restricted]
      errors.add(:approval_required, :approval_required_not_allowed)
    end

    # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
    def validate_pending_approval_request
      return if @group.new_record? || !@group.approval_required?
      approval_module_mappings = @group.approval_module_mappings.requested.agent_actions.index_by(&:actionable_data)
      observers, members, leaders, missing_leaders = [], [], [], []
      approval_module_mappings.each do |user_id, approval_mapping|
        approval_waiting_for = ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[approval_mapping.actionable_method]
        case approval_waiting_for
        when :member_addition
          observers << user_id if self[:observers] && user_id.in?(self[:final_observers])
          leaders << user_id if self[:leaders] && user_id.in?(self[:final_leaders])
        when :observer_addition
          members << user_id if self[:members] && user_id.in?(self[:final_members])
          leaders << user_id if self[:leaders] && user_id.in?(self[:final_leaders])
        when :member_leader_addition
          observers << user_id if self[:observers] && user_id.in?(self[:final_observers])
          missing_leaders << user_id if self[:leaders] && (!key?(:members) || user_id.in?(self[:final_members])) && !user_id.in?(self[:final_leaders])
        when :observer_leader_addition
          members << user_id if self[:members] && user_id.in?(self[:final_members])
          missing_leaders << user_id if self[:leaders] && (!key?(:observers) || user_id.in?(self[:final_observers])) && !user_id.in?(self[:final_leaders])
        end
      end
      add_user_mismatch_error(members, "member") if members.present?
      add_user_mismatch_error(observers, "observer") if observers.present?
      add_user_mismatch_error(leaders, "leader") if leaders.present?
      return unless missing_leaders.present?
      errors.add(:pending_leaders, :leaders_array_should_contain_pending_leader_users, list: missing_leaders.join(', '))
    end
    # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity

    def add_user_mismatch_error(user_ids, user_type)
      errors.add("#{user_type}s".to_sym, :"cannot_convert_to_#{user_type}_when_approval_request_is_pending", list: user_ids.join(', '))
    end

    def validate_pending_disble_approval_request
      return if @group.new_record? || !@group.approval_required?
      if @group.awaiting_disable_restriction_approval.present?
        errors.add(:approval_required, :cannot_alter_approval_required_disable_restriction_approval_is_pending)
      elsif @group.awaiting_disable_add_agent_approval.present?
        errors.add(:approval_required, :cannot_alter_approval_required_disable_add_agent_approval_is_pending)
      elsif @group.awaiting_delete_restricted_group_approval.present?
        errors.add(:approval_required, :cannot_alter_approval_required_delete_approval_is_pending)
      end
    end

    def validate_pending_disable_restricted_approval_request
      return if @group.new_record? || !@group.approval_required?
      if @group.awaiting_disable_restriction_approval.present?
        errors.add(:restricted, :cannot_alter_restricted_disable_restriction_approval_is_pending)
      elsif @group.awaiting_disable_add_agent_approval.present?
        errors.add(:restricted, :cannot_alter_restricted_disable_add_agent_approval_is_pending)
      elsif @group.awaiting_delete_restricted_group_approval.present?
        errors.add(:restricted, :cannot_alter_restricted_delete_approval_is_pending)
      end
    end

  def validate_new_group_workspace_id
    errors.add(:workspace_id, message: :invalid_group_workspace_id, id: self[:workspace_id]) unless Account.current.workspaces.find_by(display_id: self[:workspace_id])&.visible?
  end

  def validate_new_group_workspace_id_for_msp
    errors.add(:workspace_id, message: :invalid_group_workspace_id, id: self[:workspace_id]) if self[:workspace_id] != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

   def validate_existing_group_workspace_id
     errors.add(:workspace_id, message: :invalid_group_workspace_id_param, group_id: @group.id, ws_id: self[:workspace_id] ) unless @group.workspace_id.eql?(self[:workspace_id])
   end
 end
