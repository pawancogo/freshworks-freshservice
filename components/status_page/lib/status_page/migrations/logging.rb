# frozen_string_literal: true

module StatusPage
  module Migrations
    module Logging
      extend self
      include StatusPage::Migrations::Constants

      private

      def log_info(message)
        Rails.logger.info "#{LOG_INFO} #{self.class.name} - #{message}"
      end

      def log_id_mapping_info(fst_id, id, module_name)
        Rails.logger.info "#{LOG_ID_MAP_INFO} #{self.class.name} #{module_name}- FST ID: #{fst_id} | ID: #{id}"
      end

      def log_error(message)
        Rails.logger.error "#{LOG_ERROR} #{self.class.name} - #{message}"
      end
    end
  end
end
