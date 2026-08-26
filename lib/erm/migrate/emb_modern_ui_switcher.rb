# frozen_string_literal: true

module Erm
  module Migrate
    class EmbModernUiSwitcher
      def self.execute!(args = {})
        begin
          account = ::Account.current
          return unless account
          ::Rails.logger.info("Inside enable block for the emb_modern_ui_switcher flag for account :: #{account.id} ::: mode :: #{account.mode}")
          account.portals.each do |portal_obj|
            update_portal_preferences(portal_obj)
          end
          true
        rescue => ex
          ::Rails.logger.error("Enabling emb_modern_ui_switcher failed for account #{::Account.current.id} : #{ex.message}")
          false
        end
      end

      private

      def self.update_portal_preferences(portal)
        portal_prefs = portal.preferences
        portal_prefs[:modern_tab_color] = (portal_prefs[:tab_color] == default_classic_tab_color) ? default_modern_tab_color : portal_prefs[:tab_color]
        portal.preferences = portal_prefs
        portal.save!
      end

      def self.default_modern_tab_color
        '#276CF0'
      end

      def self.default_classic_tab_color
        '#12344D'
      end
    end
  end
end
