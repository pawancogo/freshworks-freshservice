# frozen_string_literal: true

module SkillCore
  module Skillsets
    class CreateService < BaseService
      attr_reader :conflicts_resolver_cls

      def initialize(params: {}, skillset: nil, options: {}, conflicts_resolver_cls: SkillCore::Skillsets::ConflictResolver)
        @conflicts_resolver_cls = conflicts_resolver_cls
        super(params: params, skillset: skillset, options: options)
      end

      def call
        return false if invalid_params?

        sanitize_params
        build_skillset
        return false if invalid_db_data?

        with_optimistic_retry do
          ActiveRecord::Base.transaction do
            resolve_conflicts_from_peers if override?
            skillset.save!
          end
        end
        return false if failure?

        update_last_modified_at_in_config
        success(skillset)
      end

      private

      def action
        :create
      end

      def override?
        options[:override]
      end

      def build_skillset
        @skillset = scoper.new(params)
      end

      def resolve_conflicts_from_peers
        conflicts_resolver_cls.new(skillset: skillset).call
      end
    end
  end
end
