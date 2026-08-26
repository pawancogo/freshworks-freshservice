# frozen_string_literal: true

module Itil
  class ApiChangeTemplateValidation < FilterValidation
    attr_reader :template_ids, :use_limit

    validate :validate_template_ids, if: -> { template_ids }
    validates :use_limit, data_type: { rules: String }, custom_inclusion: { in: %w(true false) }, if: -> { use_limit }

    def validate_template_ids
      begin
        templates = ActiveSupport::JSON.decode(template_ids)
        template_ids_error unless templates.is_a?(Array)
      rescue
        template_ids_error
      end
    end

    def template_ids_error
      @errors.add(:template_ids, I18n.t('validation.ticket_association.template_format').to_sym)
    end
  end
end
