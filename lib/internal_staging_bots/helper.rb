# frozen_string_literal: true
unless Rails.env.production?
  module InternalStagingBots
    module Helper
      def get_down_migrations
        Rails.logger.info "inside - get_down_migrations"
        versions = `bundle exec rake db:migrate:status | awk '$1=="down" {print $2}'`
        Rails.logger.info "inside - get_down_migrations - versions - #{versions}"
        versions.split("\n")
      end
    end
  end
end
