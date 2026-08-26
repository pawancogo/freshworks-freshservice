# frozen_string_literal: true

class UserDelegationBlueprint < ApplicationBlueprint
  view :public_api do
    fields :delegatee_id, :start_date, :end_date, :notes, :created_at
  end
end
