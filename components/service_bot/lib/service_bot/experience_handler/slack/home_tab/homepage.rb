# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::HomeTab::AuthUrlHelper
  HOME_TAB_FILTER_HANDLER = {
    tickets: ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter,
    approvals: ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter
  }.with_indifferent_access

  def initialize(params:)
    @params = params
    @account = Account.current
  end

  def call
    return error_view unless valid_access?
    HOME_TAB_FILTER_HANDLER[filter_type].new(params: @params).call
  end

  private

  def valid_access?
    check_msp? if User.current
  end

  def filter_type
    preserved_context['filter_type'] || 'tickets'
  end

  def check_msp?
    @account.esm_or_not_msp?
  end

  def error_message
    case
    when User.current.nil?
      I18n.t('answer_bot.inactive_user', host: @account.full_url)
    when !check_msp?
      I18n.t('answer_bot.slack.msp_account')
    else
      I18n.t('answer_bot.slack.non_enterprise_requesters')
    end
  end

  def error_view
    {
      'type': 'VIEW_PUBLISH',
      'user_id': profile_unique_id,
      'user_id_type': 'PROFILE_UNIQUE_ID',
      "view": SlackBlockKitBuilder.new(template: :app_home_error, params: { error_code_message: error_message }).render
    }
  end
end
