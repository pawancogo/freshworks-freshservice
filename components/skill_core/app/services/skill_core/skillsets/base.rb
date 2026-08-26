# frozen_string_literal: true

module SkillCore
  module Skillsets
    class Base
      MAX_RETRIES = 3

      attr_reader :params, :workspace, :skillset, :response, :error, :options, :validator_cls, :delegator_cls

      def initialize(params: {}, skillset: nil, options: {},
                     validator_cls: SkillCore::Skillsets::SkillsetValidation,
                     delegator_cls: SkillCore::Skillsets::SkillsetDelegator)
        @params = params
        @skillset = skillset
        @options  = options
        @workspace = options[:workspace] || ::Workspace.current
        @validator_cls = validator_cls
        @delegator_cls = delegator_cls
        @response = nil
        @error  = nil
      end

      def success?
        error.nil?
      end

      def failure?
        !success?
      end

      protected

      def scoper
        workspace.skillsets
      end

      def invalid_params?
        return false if validator.valid?(action)
        failure(validator)
        true
      end

      def invalid_db_data?
        return false if delegator.valid?
        failure(delegator)
        true
      end

      def success(response)
        @response = response
        true
      end

      def failure(response)
        @response = response
        @error = true
        false
      end

      def validator
        @_validator ||= validator_cls.new(params)
      end

      def delegator
        @_delegator ||= delegator_cls.new(
          skillset,
          options.merge(action: action)
        )
      end

      def sanitize_params
        %i[name description].each do |field|
          params[field] = sanitize(params[field]) if params[field].present?
        end
        sanitize_keywords
      end

      def sanitize_keywords
        keywords = params.dig(:meta, :keywords)
        return if keywords.blank?

        params[:meta] ||= {}
        params[:meta][:keywords] = keywords.each_with_object([]) do |kw, result|
          sanitized_keyword = sanitize(kw.to_s).strip.downcase
          result << sanitized_keyword if sanitized_keyword.present?
        end
      end

      def sanitize(value)
        RailsFullSanitizer.sanitize(value.strip)
      end

      def action
        raise NotImplementedError, "#{self.class} must implement #action"
      end
    end
  end
end
