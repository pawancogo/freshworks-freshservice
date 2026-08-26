# frozen_string_literal: true
module Export
  module ExportConcern
    extend ActiveSupport::Concern

    included do
      private

      attr_accessor :allow_export
      before_action :limit_export, only: :export_csv
    end

    def allow_export?
      allow_export
  end

    private

    def limit_export
      begin
        pending_exports = User.current.data_exports.of_type(params[:export_type]).where('status != ? and created_at > ? and last_error is null', DataExport::EXPORT_STATUS[:completed], 24.hours.ago)
        if pending_exports.count < DataExport::TICKET_EXPORT_LIMIT
          export = Account.current.data_exports.new(
                    source: DataExport::EXPORT_TYPE[params[:export_type].to_sym],
                    user_id: User.current.try(:id),
                    status: DataExport::EXPORT_STATUS[:started]
                  )
          export.options = export_options if defined?(export_options)
          export.save!
          params[:export_id] = export.id
          self.allow_export = true
        else
          self.allow_export = false
        end
      rescue => e
        Rails.logger.info("Error occurred while creating export #{e.message} : #{e.backtrace}")
        self.allow_export = false
      end
    end
  end
end
