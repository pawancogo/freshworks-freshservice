# frozen_string_literal: true

class ExportV2Controller < ApiApplicationController
  include Demo::RestrictActions
  include ExportCsvUtil
  # filters for date conversion from dd/mm/yyyy to yyyy-mm-dd
  before_action :set_date_filter, only: [:export_csv]

  def enqueue_job(params)
    SidekiqWorker.enqueue(Export::Base, params)
  end
end
