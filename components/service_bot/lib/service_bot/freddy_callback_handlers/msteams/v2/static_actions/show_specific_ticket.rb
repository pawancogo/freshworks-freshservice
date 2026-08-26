# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket
  include ServiceBot::Message::Scope

  HANDLER = {
    DM: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Dm,
    GROUP: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Group
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    HANDLER[scope].new(params: @params).call
  end

end
