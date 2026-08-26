# frozen_string_literal: true

module ServiceObjects
  module Entity
    class EntityBaseService < ::ServiceObjects::BaseServiceObject
      include EntityLogoHandling

      attr_reader :account, :user, :args, :params, :entity

      def self.call(args = {})
        new(args).call
      end

      def initialize(args)
        @account = ::Account.current
        @user = ::User.current
        @args = args || {}
        @params = (args[:entity_params] || {}).deep_symbolize_keys
        @entity = args[:entity]
      end

      def validate_record
        return unless should_perform_validation?

        entity&.valid?
        rollback_transaction if entity&.errors&.any?
      end

      private

      def should_perform_validation?
        args.dig(:options, :perform_validation) != false
      end

      def rollback_transaction
        raise ActiveRecord::Rollback
      end
    end
  end
end
