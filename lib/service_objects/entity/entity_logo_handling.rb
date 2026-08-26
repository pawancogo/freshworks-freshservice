# frozen_string_literal: true

module ServiceObjects
  module Entity
    # Logo rules: explicit null removes; omitting the key is a no-op; on update, blank non-null
    # values (e.g. "", {}) do not clear; on create, blank clears (no-op for new entity without logo).
    module EntityLogoHandling
      private

      def process_entity_logo(action:)
        return unless params.key?(:entity_logo)

        logo = params[:entity_logo]

        if logo.nil?
          clear_entity_logo
          return
        end

        return if action == :update && logo.blank?

        if logo.blank?
          clear_entity_logo
          return
        end

        apply_entity_logo_from_params
        persist_built_entity_logo if action == :create
      end

      def clear_entity_logo
        entity.entity_logo&.destroy unless entity.new_record?
      end

      def apply_entity_logo_from_params
        logo_params = normalize_logo_hash(params[:entity_logo])
        normalize_logo_content_file_name!(logo_params)
        entity.build_entity_logo(
          description: 'entity_logo',
          content: logo_params[:content],
          content_content_type: logo_params[:content_content_type],
          content_file_size: logo_params[:content_file_size],
          content_file_name: logo_params[:content_file_name]
        )
        entity.send(:attribute_will_change!, :entity_logo)
      end

      def normalize_logo_hash(logo)
        hash =
          if logo.respond_to?(:to_unsafe_h)
            logo.to_unsafe_h
          elsif logo.respond_to?(:to_h)
            logo.to_h
          else
            {}
          end
        hash.with_indifferent_access
      end

      def normalize_logo_content_file_name!(logo_params)
        return if logo_params[:content_file_name].blank?

        logo_params[:content_file_name] = logo_params[:content_file_name].to_s.strip.gsub(/\s/, '_')
      end

      def persist_built_entity_logo
        return unless entity.persisted?
        return unless entity.entity_logo&.new_record?

        entity.save
      end
    end
  end
end
