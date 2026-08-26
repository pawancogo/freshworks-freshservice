# frozen_string_literal: true

module Offboarding
  class AssetForm < ServiceForm
    include Constants
    include ::Offboarding::OffboardingFormConcern
    before_validation :store_form_data, on: :create

    scope :offboarding_asset_form, -> { where(module_id: FormService::Constants::FORM_MODULES[:offboarding_asset]) }

    def available_email_const
      notification = EMAIL_CONSTANTS.dup
      notification.first unless notification.empty?
    end

    def actors_with_reliable_fields
      visible_fields = initiator_fields
      actors_array = account.offboarding_actors_from_cache(self)
      actors_array.each do |actor|
        next if actor[:id].eql?(INITIATOR)
        actor[:visible_initiator_fields] = visible_fields & actor[:visible_initiator_fields]
      end
      actors_array
    end

    private

    def store_form_data
      form_meta = { fields: {} }
      self.form_data = form_meta
    end
  end
end
