# frozen_string_literal: true

class UserEmailBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :email, :verified, :primary_role
  end
end
