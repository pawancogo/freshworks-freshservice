# frozen_string_literal: true
require 'csv'

module Sharepoint
  module Export
    module CsvGenerator
      def self.generate_csv(records: [])
        return '' if records.empty?
        CSV.generate do |csv|
          # CSV headers
          csv << ['Document title', 'Failure reason']
          # CSV data rows
          records.each do |record|
            csv << [
              record[:title],
              record[:reason]
            ]
          end
        end
      end
      def self.filename
        "sharepoint_sync_logs_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
      end
    end
  end
end
