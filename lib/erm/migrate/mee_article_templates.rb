# frozen_string_literal: true

module Erm
  module Migrate
    class MeeArticleTemplates
      DEFAULT_ROLES_NAME = ['IT SUPERVISOR', 'BUSINESS TEAM SUPERVISOR'].freeze
      ARTICLE_TEMPLATES_PRIVILEGES = %i[publish_article_template delete_article_template].freeze

      def self.post_execute!(_args = {})
        begin
          account = Account.current
          return true unless account
          Rails.logger.info("[MeeArticleTemplates] Starting Role Migration for Article Templates for account #{account.id} (mode: #{account.mode})")
          account.roles.where(name: DEFAULT_ROLES_NAME, default: true).find_each(batch_size: 100) do |role|
            begin
              updated_privileges = role.abilities | ARTICLE_TEMPLATES_PRIVILEGES
              next if updated_privileges == role.abilities
              role.privileges = Role.privileges_mask(updated_privileges).to_s
              role.save!
            rescue => e
              Rails.logger.info("[Privilege Update failed]: Account: #{account.id}, Message: #{e.message}, Role id: #{role&.id}, Error: #{e.backtrace}")
            end
          end
          Rails.logger.info("[MeeArticleTemplates] Completed Role Migration for Article Templates for account #{account.id}")
          true
        rescue StandardError => e
          Rails.logger.error("[MeeArticleTemplates] Role Migration for Article Templates failed for account #{account.id}: #{e.message}")
          false
        end
      end
    end
  end
end
