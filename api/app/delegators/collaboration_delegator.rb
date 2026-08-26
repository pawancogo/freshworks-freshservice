# frozen_string_literal: true
class CollaborationDelegator < BaseDelegator
  def initialize(delegator_params, current_action)
    initiate_instance_vars(delegator_params, current_action)
  end

  validate :agent_has_access_to_ticket?, if: :restricted_action?
  validate :can_use_collaboration_api?, if: -> { User.current.business_agent? }
  validate :meeting_entry_exists?, if: :create_meeting_action?
  validate :meeting_delete_access?, if: :remove_meeting_action?
  validate :collab_entry_exists?, if: :collab_required_action?
  validate :thread_removal_access?, if: -> {@_current_action.eql?(:remove_thread)}
  validate :meeting_delete_check?, if: :remove_meeting_action?
  validate :can_generate_summary?, if: -> { @_current_action.eql?(:conversation_summary) }

  private

  def initiate_instance_vars(delegator_params, current_action)
    @_current_action = current_action
    @context = delegator_params[:context]
    @context_id = delegator_params[:context_id]
    @meeting_id = delegator_params[:meeting_id]
    @group_id = delegator_params[:group_id]
  end

  def context_item
    @_context_item ||= Account.current.safe_send(@context).find_by(display_id: @context_id)
  end

  def meeting_entry_exists?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if context_item.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.meeting_limit_exceeded', mod: @context.singularize), code: :duplicate_value) if context_item.meeting.present?
  end

  def agent_has_access_to_ticket?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if context_item.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :access_denied) unless User.current.send("has_#{context_item.class.name.demodulize.downcase}_permission?", context_item)
  end

  def restricted_action?
    @_current_action.in?(ServiceBot::Collaboration::Constants::RESTRICTED_ACCESS_APIS)
  end

  def meeting_delete_access?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if context_item.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.meeting_delete_access_denied', mod: @context.singularize), code: :access_denied) unless User.current.privilege?(:edit_ticket_properties, context_item)
  end

  def meeting_delete_check?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found)  if meeting_entry.blank?
  end

  def remove_meeting_action?
    @_current_action.eql?(:remove_meeting)
  end

  def create_meeting_action?
    @_current_action.eql?(:create_meeting)
  end

  def meeting_entry
    @_meeting_entry ||= Itil::CollabMeeting.find_by(id: @meeting_id)
  end

  def can_generate_summary?
    errors.add(:base, message: :access_denied, code: :access_denied) unless Account.current.ticket_summary_enabled? && User.current.privilege?(:ticket_summary_generator, context_item)
  end

  def thread_removal_access?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if context_item.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :not_found) and return if collab_entries.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if collab_entry.blank?
    context_item.workspace.make_current if Workspace.multi_workspace_mode? && context_item.workspace.present?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :access_denied) unless User.current.is_admin? || collab_entry.created_by == User.current.id
    Workspace.reset_current if Workspace.multi_workspace_mode? && context_item.workspace.present?
  end

  def collab_entries
    @_collab_entries ||= context_item.collabs
  end

  def collab_entry_exists?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) and return if context_item.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :not_found) and return if collab_entries.blank?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :item_not_found) if collab_entry.blank?
  end

  def collab_entry
    collab_entries.detect { |collab_entry| collab_entry.group_id == @group_id.to_i }
  end

  def collab_required_action?
    @_current_action.in?(ServiceBot::Collaboration::Constants::COLLAB_REQUIRED_APIS)
  end

  def can_use_collaboration_api?
    is_allowed = @_current_action.in?(ServiceBot::Collaboration::Constants::IT_WORKSPACE_ACCESSIBLE_APIS) ? true : (context_item.present? && context_item.workspace.present? && context_item.workspace.business_workspace?)
    errors.add(:workspace_access, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :access_denied) unless is_allowed
  end
end
