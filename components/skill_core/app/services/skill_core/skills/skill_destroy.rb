# frozen_string_literal: true

module SkillCore
  module Skills
    class SkillDestroy < ApplicationService
      BATCH_SIZE = 100

      def initialize(account: Account.current)
        @account = account
      end

      def call
        destroy_skills_in_batches
      end

      private

      def destroy_skills_in_batches
        @account.skills.find_each(batch_size: BATCH_SIZE) do |skill|
          begin
            skill.destroy!
          rescue => e
            Rails.logger.error("Failed to destroy skill #{skill.id}: #{e.message}")
          end
        end
      end
    end
  end
end
