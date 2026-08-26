# frozen_string_literal: true
class Itil::MoveWorkspaceDelegator < BaseDelegator
  validate_for_account :validate_workspace_id, mode: :itsm
  validate_for_account :validate_workspace_id_for_msp, mode: :msp, if: -> { Account.current.msp_client_acl? }
  validate_for_account :validate_agent_id, mode: :itsm, if: -> { @agent_id.present? }
  validate_for_account :validate_agent_id_for_msp, mode: :msp, if: -> { Account.current.msp_client_acl? && @agent_id.present? }
  validate_for_account :validate_group_id, mode: :itsm, if: -> { @group_id.present? }
  validate_for_account :validate_group_id_for_msp, mode: :msp, if: -> { Account.current.msp_client_acl? && @group_id.present? }
  validate_for_account :validate_agent_group, mode: :itsm, if: -> { @agent_id.present? and @group_id.present? }
  validate_for_account :validate_agent_group_for_msp, mode: :msp, if: -> { Account.current.msp_client_acl? && @agent_id.present? && @group_id.present? }
  validate_for_account :validate_target_client, mode: :msp
  validate_for_account :validate_requester_id, mode: :msp, if: -> { @requester_id.present? }
  validate :validate_active_workspace, if: -> { module_name.eql?(:purchase_order) }
  validate_for_account :validate_active_workspace_for_msp, mode: :msp

  def initialize(options)
    @workspace_id = options['workspace_id']
    @group_id = options['group_id']
    @agent_key = options['agent_key']
    @agent_id = options[@agent_key]
    @requester_id = options['requester_id']
    @privilege_name = options['privilege_name']
    @workspace = Workspace.find_by(display_id: @workspace_id)
    @module_name = options['module_name']
  end

  private

  attr_accessor :workspace_id, :group_id, :agent_id , :id, :agent_key, :privilege_name , :workspace, :module_name, :requester_id

  def validate_workspace_id
    ws_ids = User.current.user_workspaces_exclude_global(privilege_name).map(&:display_id)
    errors.add(:workspace_id, I18n.t(:'flash.agents.user_not_mapped_to_workspace')) unless ws_ids.include?(workspace_id.to_i)
  end

  def validate_workspace_id_for_msp
    ws_ids = User.current.user_workspaces(privilege_name).map(&:display_id)
    errors.add(:workspace_id, I18n.t(:'flash.agents.user_not_mapped_to_workspace')) unless ws_ids.include?(workspace_id.to_i)
  end

  def validate_active_workspace
    errors.add(:workspace_id, I18n.t(:'flash.agents.workspace_id_not_active')) unless workspace.active?
  end
  # Added alias method since using same validation method for different mode overrides the first one.
  alias_method :validate_active_workspace_for_msp, :validate_active_workspace

  def validate_target_client
    errors.add(:workspace_id, I18n.t('api_error_messages.move.invalid_target_client')) if workspace.default_workspace?
  end

  def validate_requester_id
    errors.add(:requester_id, I18n.t('flash.agents.user_not_mapped_to_workspace')) unless user_exists_in_workspace?(requester_id)
  end

  def validate_agent_id
    errors.add(@agent_key.to_sym, I18n.t('itil.change.tasks.invalid_agent')) unless agent_exists_in_workspace?(agent_id)
  end
  alias_method :validate_agent_id_for_msp, :validate_agent_id

  def validate_group_id
    group = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: workspace).call.detect { |grp| group_id == grp.id }
    errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) if group.blank?
  end
  alias_method :validate_group_id_for_msp, :validate_group_id

  def validate_agent_group
    mapping_result = WorkspaceStrategies::Scoper::Base.new(mod: :agent_groups, workspace: workspace).call.where(user_id: agent_id, group_id: group_id, observer: false).exists?
    errors.add("#{agent_key}_and_group_id".to_sym, I18n.t('itil.change.tasks.invalid_agent_group')) unless mapping_result
  end
  alias_method :validate_agent_group_for_msp, :validate_agent_group

  def agent_exists_in_workspace?(user_id)
    workspace.agents_from_cache.any? { |agent| agent.user_id == user_id }
  end

  def user_exists_in_workspace?(user_id)
    workspace.associated_users.exists?(user_id)
  end
end
