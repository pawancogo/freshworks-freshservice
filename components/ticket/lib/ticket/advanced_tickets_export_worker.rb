# frozen_string_literal: true
module Ticket
  class AdvancedTicketsExportWorker < Struct.new(:export_params)
    include ::Ticket::TicketField::TicketStatus
    include Helpdesk::Utils::LocaleMethods
    include Export::Util
    include ::Ticket::ExportCommonMethods
    include TpcrExportMethods

    attr_accessor :data_export, :es_filter_obj

    def perform
      begin
        initialize_params
        set_current_user(export_params[:current_user_id])
        set_locale
        check_and_create_export('ticket', get_options)
        add_state_filter_conditions(export_params[:ticket_state_filter])
        item_data
        total_tickets_count = @es_filter_obj.count
        if total_tickets_count.zero?
          send_no_ticket_email
        else
          batch_itr = 1
          batch_process_needed = (total_tickets_count / batch_size_limit).to_i + (find_iteration(total_tickets_count, batch_size_limit) ? 0 : 1)
          # params definition
          # batch_process_needed: this variable would identify whether the process needs to perform in multiple batches/single batch
          # batch/batch_itr : while iterating to enqueue, each batch value will be assigned to params[:batch] after incrementing using batch_itr
          # find_iteration : this is used to when situation like when total_tickets_count = 20235 .at that time we need 3 batches where batch_process_needed will give 2 batches from prev calcualation
          export_params[:page] = 1
          export_params[:per_page] = 100
          export_params[:batch_size] = batch_process_needed
          export_params[:batch_pages] = 100 # Max pages each batch can hit with per_page 100. (Total 10k tickets)
          export_params[:data_export_id] = @data_export.id
          if batch_process_needed > 1
            batch_process_needed.times do
              export_params[:batch] = batch_itr
              add_batch_conditions(batch_itr) if batch_itr > 1
              export_params[:batch_pages] = last_batch_pages(total_tickets_count) if batch_itr.eql?(batch_process_needed)
              update_ticket_export_batch_status(batch_itr, DataExport::TICKET_BATCH_EXPORT_STATUS[:enqueued])
              SidekiqWorker.enqueue(Export::TicketsBatchExport, export_params)
              batch_itr += 1
            end
          else
            export_params[:batch] = batch_itr
            export_params[:batch_pages] = (total_tickets_count / export_params[:per_page]).to_i + (find_iteration(total_tickets_count, export_params[:per_page]) ? 0 : 1)
            SidekiqWorker.enqueue(Export::TicketsBatchExport, export_params)
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
        send_email_on_failure
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    def get_options
      Ticket::TicketDataExport::TicketExportOptionsService.build_options(export_params)
    end

    private

    def initialize_params
      export_params.symbolize_keys!
      file_formats = %w(csv xls xlsx)
      export_params[:format] = file_formats[0] unless file_formats.include? export_params[:format]
      @export_type = export_params[:export_type]
    end

    def item_data(page = 1, per_page = 30)
      export_params[:action] = 'export'
      es_params = export_params.merge(page: page, per_page: per_page)
      @es_filter_obj = Filter::TicketEsFilter.new(es_params)
      @es_filter_obj.filter(export_params[:advanced_data_hash].present?)
    end

    def export_sort_by
      return super if Account.current.itsm_ticket_export_id_sort?
      ApiSearchConstants::SORT_BY
    end

    def add_batch_conditions(batch_itr)
      return super if Account.current.itsm_ticket_export_id_sort?
      prev_last_ticket = item_data(100, 100).last
      remove_batch_condition if batch_itr > 2
      conditions = [{ "condition" => "created_at", "operator" => "is_greater_than", "value" => prev_last_ticket.created_at, "batch_condition" => true }]
      add_conditions(conditions)
    end

    def send_no_ticket_email
      DataExportMailer.no_tickets({ user: User.current,
        domain: export_params[:portal_url],
        portal_name: export_params[:portal_name]
      }).deliver_custom
      @data_export.destroy
    end
  end
end
