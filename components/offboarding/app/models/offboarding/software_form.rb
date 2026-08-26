# frozen_string_literal: true
module Offboarding
  class SoftwareForm < ServiceForm
    include Constants
    include ::Offboarding::OffboardingFormConcern
    before_validation :store_form_data, on: :create

    scope :offboading_sw_form, -> { where(module_id: FormService::Constants::FORM_MODULES[:offboarding_software]) }

    def actors_with_reliable_fields
      visible_fields = initiator_fields
      actors_array = account.offboarding_actors_from_cache(self)
      actors_array.each do |actor|
        next if actor[:id].eql?(INITIATOR)
        actor[:visible_initiator_fields] = visible_fields & actor[:visible_initiator_fields]
      end
      actors_array
    end

    def software_statuses(actor_id)
      return if actor_id.nil?
      form_data[:actors].find { |field| field[:id] == actor_id }&.fetch(:software_statuses, nil)
    end

    def software_status_enabled(actor_id)
      form_data[:actors].any? { |actor| actor[:id] == actor_id && actor.key?(:software_statuses) }
    end

    private

    def store_form_data
      form_meta = { fields: {} }
      self.form_data = form_meta
    end
  end
end
