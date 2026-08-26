# frozen_string_literal: true
module Offboarding
  class InitiatorFormField < ServiceFormField
    include ::Formserv::FormField
    include ::Formserv::CentralService

    inherits_field field_choice_class: 'Offboarding::InitiatorFormFieldChoice', form_id: 'initiator_form_id'

    include ::Formserv::FormFieldOverridableMethods
    central_publishable central_target: :employee_offboarding_field, blueprint: OffboardingInitiatorFormFieldBlueprint, formserv: true
    before_save :trim_label, if: Proc.new { label.length > 255 || content_field? && field_options['content_name'].length > 255 }
    before_save :trim_content_details, if: -> { content_field? }
    before_save :validate_static_rich_text_field, if: Proc.new { content_field? && id.blank? }
    after_save :hard_delete, if: :deleted?
    before_save :bo_lookup_params, if: Proc.new { !deleted && all_lookup_field? && bo_lookup? }

    def actor_id
      INITIATOR
    end

    def prefered_ff_col
      name.eql?('cf_employee_email') ? 'lf_bigint_email' : nil
    end
  end
end
