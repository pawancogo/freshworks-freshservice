# frozen_string_literal: true
module Offboarding
  module AssetForms
    class ActorsController < Offboarding::BaseActorsController
      private

      def scoper
        current_account.offboarding_asset_form
      end
    end
  end
end
