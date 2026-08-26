# frozen_string_literal: true

class VirtualAgent::Metrics::ReplyOrNote
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    ",body:#{reply_body},scope:#{scope}"
  end

  private

  def scope
    @params[:action_block][:scope].downcase
  end

  def reply_body
    textbox_value('reply') ||  textbox_value('private_note')
  end
end
