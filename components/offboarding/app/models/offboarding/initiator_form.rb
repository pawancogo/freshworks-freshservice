# frozen_string_literal: true
module Offboarding
  class InitiatorForm < ServiceForm
    include Constants
    include ::Offboarding::OffboardingFormConcern
    before_validation :store_form_data, on: :create
    include ::Formserv::EobFormFieldCentralMethods
    include ::UtilityConcerns::CentralService

    belongs_to :account

    scope :offboarding_form, -> { where(module_id: FormService::Constants::FORM_MODULES[:offboarding]) }

    acts_as_form field_class: 'Offboarding::InitiatorFormField',
               form_id: 'service_form_id',
               legacy_field_types_support: true

    include LookupFields::LegacyConstants

    def after_commit_callbacks(_actor_id = nil)
      sync_to_db
      save!
      clear_actors_cache
      version_update
    end

    def clear_eof_groups
      account.clear_offboarding_groups_from_cache
    end

    def eof_ticket_flag(mod)
      form_data[mod]
    end

    def update_eof_ticket_flag(mod, value)
      form_data[mod] = value
    end

    def actors_from_cache (email_template = false)
      account.offboarding_actors_from_cache(self)
    end
    alias_method :actors, :actors_from_cache

    [:department, :reporting_manager].each do |elem|
      define_method("#{elem}_field") do
        form_data.dig(:approvals, :fields, elem)
      end
    end

    def auto_approve?(field) # field is reporting manager or dept
      form_data.dig(:approvals, :auto_approve, field)
    end

    private

    def store_form_data
      form_meta = { fields: {}, groups: {} }
      self.form_data = form_meta
    end
  end
end
