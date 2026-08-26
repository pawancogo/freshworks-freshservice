# frozen_string_literal: true

class ServiceBot::Slack::ChannelLink
  def initialize(params:)
    @params = params
  end

  def call
    channel_link
  end

  private

  def channel_link
    return unless slack_permalink
    "<br><a href=\"#{slack_permalink}\">#{view_in_slack} <i class=\"ficon-open-in-new-window\" aria-label=\"#{external_link}\"></i></a>"
  end

  def slack_permalink
    @_slack_permalink ||= ServiceBot::Actions::SlackPermalink.new(params: @params).call
  end

  def external_link
    I18n.t('portal.aria.external_link')
  end

  def view_in_slack
    I18n.t('integrations.service_bot.view_in.slack')
  end
end
