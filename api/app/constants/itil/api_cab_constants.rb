# frozen_string_literal: true
module Itil
  module ApiCabConstants
    ALLOWED_INCLUDE_PARAMS = %w(member_details).freeze
    ALLOWED_CREATE_PARAMS = %w(name description add_members).freeze
    ALLOWED_UPDATE_PARAMS = ALLOWED_CREATE_PARAMS | %w(remove_members).freeze
  end
end
