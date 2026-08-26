# frozen_string_literal: true

module Erm
  module Migrate
    class MspCannedRespUiV2
      def self.execute!(_args = {})
        begin
          account = Account.current

          # Check if account already has canned responses - if yes, skip entirely
          if account.canned_responses.exists?
            Rails.logger.info("MSP Canned Response migration:: Account:#{account.id}: Skipping - account already has canned responses")
            return true
          end

          # Seed account-level canned responses
          seed_account_canned_responses(account)

          # Seed workspace-level canned responses for all workspaces
          seed_workspace_canned_responses(account)

          Rails.logger.info("MSP Canned Response migration:: Account:#{account.id}: Seeded successfully")
          true
        rescue StandardError => e
          Rails.logger.error("MSP Canned Response migration failed for account #{account.id}: #{e.message}")
          false
        end
      end

      private

      def self.seed_account_canned_responses(account)
        Rails.logger.info("Seeding account-level canned responses for account #{account.id}")
        Seeds::Account::Msp::CannedResponses.new.seed
      end

      def self.seed_workspace_canned_responses(account)
        Rails.logger.info("Seeding workspace-level canned responses for account #{account.id}")

        workspaces = account.workspaces
        workspaces.each do |workspace|
          begin
            workspace.make_current
            Rails.logger.info("Seeding workspace #{workspace.display_id} for account #{account.id}")
            Seeds::Workspace::Msp::CannedResponses.new.seed
            Rails.logger.info("Successfully seeded workspace #{workspace.display_id} for account #{account.id}")
          rescue => ex
            Rails.logger.error("Error seeding workspace #{workspace.display_id} for account #{account.id}: #{ex.message}")
            raise ex
          end
        end
      end
    end
  end
end
