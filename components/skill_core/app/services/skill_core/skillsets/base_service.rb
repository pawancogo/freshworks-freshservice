# frozen_string_literal: true

module SkillCore
  module Skillsets
    class BaseService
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

      def update_last_modified_at_in_config
        skillset_config = ::Config.ws_skillset(workspace)
        skillset_config.update_column(:config, skillset_config.config.merge(last_modified_at: Time.zone.now.utc.iso8601))
        Config.clear_cache_for(:ws_skillset, workspace.display_id)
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
        params[:meta][:keywords] = keywords.each_with_object(Set.new) do |kw, result|
          sanitized_keyword = sanitize(kw.to_s).downcase
          result << sanitized_keyword if sanitized_keyword.present?
        end.to_a
      end

      def sanitize(value)
        RailsFullSanitizer.sanitize(strip_emojis(value).strip)
      end

      def strip_emojis(value)
        value.gsub(/[\p{Extended_Pictographic}\p{So}\uFE0F\uFE0E\u200D]/u, '')
      end

      def with_optimistic_retry
        attempt = 0

        begin
          attempt += 1
          yield(attempt > 1)

        rescue ActiveRecord::StaleObjectError => err
          retry if attempt < MAX_RETRIES

          err.record.errors.add(:base, I18n.t('activerecord.errors.models.skillset.stale_object'), code: :item_out_of_sync)
          failure(err.record)
        end
      end

      def action
        raise NotImplementedError, "#{self.class} must implement #action"
      end
    end
  end
end
