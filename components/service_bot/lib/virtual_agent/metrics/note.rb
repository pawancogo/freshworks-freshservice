# frozen_string_literal: true

class VirtualAgent::Metrics::Note
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    ",body:#{private_note_body},scope:#{scope}"
  end

  private

  def private_note_body
    textbox_value('private_note')
  end

  def scope
    @params[:action_block][:scope].downcase
  end
end
