# frozen_string_literal: true
module Offboarding
  module SoftwareForms
    class ActorsController < Offboarding::BaseActorsController
      private

      def scoper
        current_account.offboarding_software_form
      end
    end
  end
end
