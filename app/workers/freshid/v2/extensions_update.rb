# frozen_string_literal: true

module Freshid
  module V2
    class ExtensionsUpdate < BaseWorker
      # This worker will not be sent to the dead queue
      sidekiq_options queue: :freshid_account_details_update, retry: 1, backtrace: true, failures: :exhausted
      sidekiq_retry_in { |_c| 2 }

      def perform(args)
        Rails.logger.info("Freshid::V2::ExtensionsUpdate for #{args.inspect} Started")
        unless validate_args(args)
          Rails.logger.error('Freshid::V2::ExtensionsUpdate - entity validation failed')
          return
        end

        perform_update(args)
      ensure
        Rails.logger.info("Freshid::V2::ExtensionsUpdate for #{args.inspect} Ended")
      end

      private

      def get_extension_class(entity_class)
        extension_class = Freshid::V2::Extensions::Factory::EXTENSION_CLASS_NAME[entity_class.underscore.to_sym]
        raise Freshid::V2::Extensions::FreshidExtensionError, 'Invalid extension class' if extension_class.nil?

        extension_class
      end

      def perform_update(args)
        payload = args[:payload].deep_symbolize_keys
        entity_class = args[:entity_class]
        get_extension_class(entity_class).new(payload[:meta]).update(payload[:data])
      rescue => e
        Rails.logger.info("Error in Freshid::V2::ExtensionsUpdate for #{args.inspect} - #{e.message} #{e.backtrace.join("\n")}")
        raise(e)
      end

      # Validates the entity class and ID, ensuring the user is not deleted
      def validate_args(args)
        validation_entity = %w[User Agent]
        entity_class = args[:entity_class]
        entity_id = args[:entity_id]
        return true unless validation_entity.include?(entity_class)

        if entity_class == 'User'
          user = ::User.find(entity_id)
        else
          user = ::Agent.find(entity_id).user
          raise ActiveRecord::RecordNotFound, "User not found for Agent with ID #{entity_id}" unless user
        end
        !user.deleted?
      rescue ActiveRecord::RecordNotFound => e
        Rails.logger.error("Freshid::V2::ExtensionsUpdate - Record not found for #{entity_class} with ID #{entity_id}: #{e.message}")
        false
      end
    end
  end
end
