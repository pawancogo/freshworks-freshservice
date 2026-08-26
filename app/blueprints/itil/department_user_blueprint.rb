# frozen_string_literal: true
module Itil
  class DepartmentUserBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :department_id, :user_id
    end
  end
end
