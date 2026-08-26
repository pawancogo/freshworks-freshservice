# frozen_string_literal: true
module Itil
  class AdvancedItilExportWorker < Struct.new(:export_params)
    include Helpdesk::Utils::LocaleMethods
    include Itil::ExportCommonMethods
    include TpcrExportMethods

    attr_accessor :data_export, :es_filter_obj

    def perform
      begin
        setup_data_for_export
        add_state_filter_conditions(export_params[:state_filter])
        item_data
        total_items_count = @es_filter_obj.count

        # Exit if no data to export
        send_no_export_data_email and return if total_items_count.zero?

        # Proceed to process export
        process_export(total_items_count)
      rescue => e
        NewRelic::Agent.notice_error(e)
        @data_export&.failure!(e.message + '\n' + e.backtrace.join('\n'))
        send_email_on_failure
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    private

    def setup_data_for_export
      initialize_params
      init_workspace_context
      set_current_user(export_params[:current_user_id])
      set_locale
      check_and_create_export
    end

    def item_data(page = 1, per_page = 30)
      es_params = export_params.merge(type: @export_type, page: page, per_page: per_page)
      @es_filter_obj = Itil::ItilEsFilter.new(es_params)
      @es_filter_obj.filter(export_params[:advanced_data_hash].present?)
    end

    def process_export(total_items_count)
      batch_itr = 1
      batch_process_needed = batch_pages_count(total_items_count, batch_size_limit)
      append_export_batch_params(batch_process_needed)

      # single export process
      enqueue_export_params(batch_itr, total_items_count) and return unless batch_process_needed > 1

      # multi export process
      batch_process_needed.times do
        process_batch_data(batch_itr, total_items_count, batch_process_needed)
        batch_itr += 1
      end
    end

    def append_export_batch_params(batches_count)
      export_params[:page] = 1
      export_params[:per_page] = 100
      export_params[:batch_size] = batches_count
      export_params[:batch_pages] = 100
      export_params[:data_export_id] = @data_export.id
    end

    def process_batch_data(batch_itr, total_items_count, batch_process_needed)
      export_params[:batch] = batch_itr
      add_batch_conditions(batch_itr) if batch_itr > 1
      export_params[:batch_pages] = last_batch_pages(total_items_count) if batch_itr.eql?(batch_process_needed)
      update_itil_export_batch_status(batch_itr, DataExport::TICKET_BATCH_EXPORT_STATUS[:enqueued])
      SidekiqWorker.enqueue(::Export::PcrBatchExport, export_params)
    end

    def enqueue_export_params(batch_itr, total_items_count)
      export_params[:batch] = batch_itr
      export_params[:batch_pages] = batch_pages_count(total_items_count, export_params[:per_page])
      SidekiqWorker.enqueue(::Export::PcrBatchExport, export_params)
    end

    def batch_pages_count(total_items_count, limit)
      (total_items_count / limit).to_i + (find_iteration(total_items_count, limit) ? 0 : 1)
    end
  end
end
