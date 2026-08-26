# frozen_string_literal: true
module Search
  module V2
    module Mobile
      class SuggestController < Search::V2::SpotlightController
        SEARCH_CLASSES_FOR_FILTERS = %w[ticket archived_tickets].freeze

        before_action :set_native_mobile, only: [:index]
        before_action :parse_search_filters, only: [:index]
        before_action :set_mobile_search_context, only: [:index]

        def index
          search(esv2_agent_models)
        end

        def changes
          @search_context = :changes_global_search
          @klasses = ['Itil::Change'] if privilege?(:view_changes)
          if !@klasses.empty?
            search(esv2_agent_models)
          else
            @result_json[:results] = []
            handle_rendering
          end
        end

        private

        # This is temporary, will remove after mobile team makes the changes required for KBase multilingual
        def construct_es_params
          super.tap do |es_params|
            if @search_context == :solutions_global_search
              es_params[:freshquery] = "#{es_params[:freshquery]} AND " if es_params[:freshquery].present?
              es_params[:freshquery] = "#{es_params[:freshquery]}#{Solution::Language.freshquery}"
            end
          end
        end

        # Mobile passes model to scan as param rather than path like web
        def esv2_mobile_klasses
          mobile_klasses = []

          case params[:search_class].to_sym
          when :ticket
            mobile_klasses.push('Helpdesk::Ticket')
          when :solutions
            @search_context = :solutions_global_search
            mobile_klasses.push('Solution::Article') if privilege?(:view_solutions)
          when :customer
            @search_context = :contacts_global_search
            mobile_klasses.push('User') if privilege?(:view_contacts)
          when :archived_tickets
            mobile_klasses.push('ArchiveTicket')
          when :configitems
            @search_context = :assets_global_search
            mobile_klasses.push('Cmdb::ConfigItem') if privilege?(:view_ci)
          end
          mobile_klasses
        end

        # Parse data_hash parameter directly without saving to Redis
        # Only process filters for ticket and archived_tickets search classes
        # Expects data in the format:
        # [{"value":["2"],"condition":"status","type":"default"}]
        def parse_search_filters
          return unless params[:data_hash]
          return unless SEARCH_CLASSES_FOR_FILTERS.include?(params[:search_class].to_s)

          begin
            data = JSON.parse(params[:data_hash])
            @current_options = {}
            process_filter_data(data)
          rescue => e
            handle_filter_error(e, 'Invalid data_hash JSON')
          end
        end

        # Process filter data and convert to options hash
        def process_filter_data(data)
          query_hash = ::Ticket::TicketFilterQueryHash.new(data, current_context)
          system_format = query_hash.to_system_format
          # Process system format data but get type from original data
          index = 0
          while index < system_format.size
            query = system_format[index]
            original_query = data[index]
            extract_query_value(query, original_query['type'])
            index += 1
          end
        end

        # Extract values from a query and add to current_options
        def extract_query_value(query, type)
          condition = query['condition'].to_s
          if type == 'custom_field'
              column = condition.split('.').last
              @current_options[column] = query['value']
          else
              @current_options[condition] = query['value']
          end
        end

        # Handle filter parsing errors
        def handle_filter_error(error, message)
          Rails.logger.error "#{message}: #{error.message}"
          @current_options = {}
        end

        def set_mobile_search_context
          case params[:search_class].to_sym
              when :ticket
                @search_context = @current_options.present? ? :filtered_ticket_search : :tickets_global_search
              when :archived_tickets
                @search_context = @current_options.present? ? :filtered_archive_ticket_search : :archive_tickets_global_search
          end
        end

        def process_results
          @result_json[:results] = @result_set.map(&:to_mob_json_search)
          # This block might not be used by mobile. But just in case.
          # @result_json[:current_page] = @current_page
          # @total_pages                = (@result_set.total_entries.to_f / @size).ceil
          handle_rendering
        end

        def handle_rendering
          respond_to do |format|
            format.any(:nmobile, :json) do
              render json: (@klasses.include?('Itil::Change') ? @result_json : @result_json[:results])
            end
          end
        end

        def initialize_search_parameters
          super
          @klasses = esv2_mobile_klasses if params[:search_class]
        end

        # Provide the current workspace context for TicketFilterQueryHash
        def current_context
          @current_context ||= begin
            workspace_id = params[:workspace_id] || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
            Account.current.workspaces_from_cache_by_display_ids.fetch(workspace_id,
              Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end
        end

        # ESType - [model, associations] mapping
        # Needed for loading records from DB
        #
        def esv2_agent_models
          @@esv2_mobile_suggest ||= {
            'ticket'        => { model: 'Helpdesk::Ticket', associations: [{ flexifield: :flexifield_def }, :ticket_states, :ticket_body, :ticket_status, { requester: :avatar } ] },
            'article'       => { model: 'Solution::Article', associations: [] },
            'user'          => { model: 'User', associations: [ :avatar ] },
            'configitem'    => { model: 'Cmdb::ConfigItem', associations: [] },
            'change'        => { model: 'Itil::Change', associations: [] },
            'archiveticket' => { model: 'Helpdesk::ArchivedDB::Ticket' , associations: [] , find_by: :ticket_id }
          }
        end
      end
    end
  end
end
