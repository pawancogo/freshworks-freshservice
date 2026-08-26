# frozen_string_literal: true
class CollaborationValidation < ApiValidation
  attr_accessor :redirect_url, :tool, :context, :context_id

  def initialize(request_params, current_action)
    @is_current_action_oauth = current_action.eql?(:oauth)
    @_current_action = current_action
    super(request_params)
  end

  validate :bot_installed_check
  validate :app_enabled_check
  validate :fresh_id_v2_check
  validates :tool, data_type: { required: true, rules: String }, custom_inclusion: { in: %w[ms_teams slack] }
  validate :redirection_not_given_check, if: -> { @is_current_action_oauth }
  validate :create_group_flag_enabled_check, if: -> { @tool.eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) && @_current_action.eql?(:create_group) }
  validate :allowed_under_current_plan?, if: :plan_restricted_action?
  validate :context_type_exists?, if: :context_item_needed?

  def bot_installed_check
    errors.add(:base, message: :bot_not_installed_from_admin, code: :operation_not_allowed) if (@tool == ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) ? Account.current.msteams_app.blank? : Account.current.slack_app.blank?
  end

  def app_enabled_check
    errors.add(:base, message: :app_flag_not_enabled, tool: @tool.camelize, code: :operation_not_allowed ) if ::Config.collaboration.config.dig(@tool.to_sym, :enabled).blank?
  end

  def redirection_not_given_check
    errors.add(:base, message: :redirection_not_given) if @redirect_url.blank?
  end

  def fresh_id_v2_check
    errors.add(:base, message: :collab_not_supported_on_fresh_id_V1) unless Account.current.freshid_org_v2_enabled?
  end

  def create_group_flag_enabled_check
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :not_allowed) if ::Config.collaboration.config.dig(@tool.to_sym, :allow_channel_creation).blank?
  end

  def plan_restricted_action?
    @_current_action.in?(ServiceBot::Collaboration::Constants::PLAN_RESTRICTED_APIS)
  end

  def allowed_under_current_plan?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :access_denied) unless SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[Account.current.subscription.plan_id].in?(ServiceBot::Collaboration::Constants::ALLOWED_PLANS)
  end

  def context_item_needed?
    @_current_action.in?(ServiceBot::Collaboration::Constants::API_NEEDING_CONTEXT_ITEM)
  end

  def context_type_exists?
    errors.add(:base, message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: @context.singularize), code: :access_denied) unless @context.in?(ServiceBot::Collaboration::Constants::ALLOWED_CONTEXT_VALUES)
  end
end
