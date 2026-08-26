# frozen_string_literal: true
class MobileLoginBlueprint < ApplicationBlueprint
  view :login_success do
    fields :token , :email, :is_agent, :requester_name, :account_id, :user_id
    fields :is_occasional_agent, :is_daypass_consumed
  end
end
