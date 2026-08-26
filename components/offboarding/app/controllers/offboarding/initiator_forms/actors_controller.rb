# frozen_string_literal: true
module Offboarding
  module InitiatorForms
    class ActorsController < Offboarding::BaseActorsController
      private

      def scoper
        current_account.employee_offboarding_form
      end
    end
  end
end
