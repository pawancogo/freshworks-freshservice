# frozen_string_literal: true
module Task
  module TaskFilterMethods
    include CommonFilterMethods

    def can_manage?(view)
      return false unless view[:id].is_a? Numeric
      current_user.is_admin? or view[:user_id] == current_user.id
    end
  end
end
