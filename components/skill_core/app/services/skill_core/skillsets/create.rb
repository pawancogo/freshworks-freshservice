# frozen_string_literal: true

module SkillCore
  module Skillsets
    class Create < Base
      attr_reader :conflicts_resolver_cls

      def initialize(params: {}, skillset: nil, options: {}, conflicts_resolver_cls: SkillCore::Skillsets::ConflictResolver)
        @conflicts_resolver_cls = conflicts_resolver_cls
        super(params: params, skillset: skillset, options: options)
      end

      def call
        attempt = 0

        return false if invalid_params?

        sanitize_params
        build_skillset
        return false if invalid_db_data?

        begin
          attempt += 1

          ActiveRecord::Base.transaction do
            resolve_conflicts_from_peers if override?
            skillset.save!
          end

        rescue ActiveRecord::StaleObjectError => err
          retry if attempt < MAX_RETRIES

          err.record.errors.add(:base, I18n.t('activerecord.errors.models.skillset.stale_object'), code: :item_out_of_sync)
          return failure(err.record)
        end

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
