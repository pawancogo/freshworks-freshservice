# frozen_string_literal: true
module Itil
  module EmberControllerMethods
    include ExportCsvUtil

    # Public API sorting parameter mapping - only includes parameters allowed for public API
    SORT_PARAMS_HASH = {
      order_type: :wf_order_type,
      order_by: :wf_order
    }.deep_freeze

    ASSIGN_CLEAN_HASH = {
      query_hash: :data_hash,
      advanced_query_hash: :advanced_data_hash,
      filter: :filter_name,
      **SORT_PARAMS_HASH
    }.deep_freeze

    private

    def sanitize_params_for_ember
      return unless private_index_action?
      params[:include] = params[:include].split(',').map!(&:strip) if params[:include]
      if params[:query_hash].present?
        convert_to_system_format(:query_hash)
      elsif params[:advanced_query_hash].present?
        convert_to_system_format(:advanced_query_hash)
      end
      ParamsHelper.assign_and_clean_params(ASSIGN_CLEAN_HASH, params)
    end

    def convert_to_system_format(query_hash_key)
      system_format = query_hash_class.new(JSON.parse(params[query_hash_key]), current_context, query_hash_key.eql?(:advanced_query_hash)).to_system_format
      params[query_hash_key] = system_format.to_json
    rescue JSON::ParserError => e
      Rails.logger.error("Error occurred while parsing query hash params with message #{e.message}, params: #{params.inspect}")
      NewRelic::Agent.notice_error(e)
      raise StandardError.new('Incorrect query hash')
    end

    def ember_custom_cache?
      params[:cache].eql?('true')
    end

    def private_index_action?
      @private_index_call ||= private_api? && index? && ember_view? # Add native mobile check when Change Ember List API is introduced
    end

    def ember_custom_search?
      return @ember_custom_search if defined?(@ember_custom_search)

      @ember_custom_search = params[:data_hash].present? || params[:advanced_data_hash].present?
    end

    def cache_filter_params?
      ((current_action?('filtered_index') && custom_search?) || (private_index_action? && ember_custom_cache?))
    end

    def render_private_api_index
      fetch_private_index_data
      render_index_options_view(build_meta)
    end

    def fetch_private_index_data
      @selected_columns = @personalised_columns_view ? @personalised_columns_view.data_set["columns"].symbolize_keys! : {}
      fetch_data_for_table_ui
    end

    def build_meta
      pagy_obj = defined?(@pagy) ? @pagy : @es_filter_obj
      { offset: pagy_obj.offset, has_next: pagy_obj.next.present? }
    end

    def render_index_options_view(meta)
      if adjacent_items_only?
        blueprint_options = { view: :adjacent_items_private, root: cname.pluralize.to_sym, meta: meta }
      else
        blueprint_options = { view: :table_ui_private, root: cname.pluralize.to_sym, include: params[:include],
          unescape_html: ember_source?, type_cast_num_to_str: ember_source?,
          custom_translate: true, meta: meta }
        blueprint_options[:selected_columns] = @selected_columns.keys.map(&:to_s)
      end
      status = meta[:search_error].present? ? 206 : 200
      render_view(blue_print, @items, status, blueprint_options)
    end

    def fetch_count_from_es
      begin
        items_count = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{view: params[:filter_name],
            module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[cname.to_sym],
            data_hash: (params[:filter_name].blank? || params[:unsaved_view] || params[:data_hash] ) ? decoded_data_hash : nil }]).fetch_count['total']
      rescue => e
        NewRelic::Agent.notice_error(e)
        items_count = fetch_data_for_table_ui
      end
      @response_data = { cname.pluralize.to_sym => [], count: items_count }
      render '/response'
    end

    def decoded_data_hash
      data_hash = params[:data_hash].is_a?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
      data_hash.push({ 'condition' => 'deleted', 'operator' => 'is', 'value' => false }) if data_hash && !params[:filter_name].eql?('deleted')
      data_hash
    end

    def validate_export_params
      params[cname].permit(export_permittable_keys)
      params[cname][:date_filter] = params[cname][:date_filter].to_i
      itil_export_validation = ::Itil::ItilExportValidation.new(params[cname])
      render_errors(itil_export_validation.errors, itil_export_validation.error_options || {} ) unless itil_export_validation.valid?
    end

    def sanitize_export_params
      params[cname][:export_type] = cname
      params[cname][:exporter_type] = :itil
      params[cname][:skip_fields_check] = true # Added this to avoid the same validation in the tickets_export_worker class
      map_custom_field_names
      params[cname][:export_fields].merge!(params[cname][:custom_fields])
      itil_export_delegator = ::Itil::ItilExportDelegator.new(params, cname)
      render_errors(itil_export_delegator.errors, itil_export_delegator.error_options || {} ) and return unless itil_export_delegator.valid?
      params[cname][:data_hash] = params[cname][:data_hash].present? ? query_hash_class.new(params[cname][:data_hash], current_context).to_system_format : '[]' # to handle any in created filter case added '[]' if data_hash is nil
      params[cname][:advanced_data_hash] = params[cname][:advanced_data_hash].present? ? query_hash_class.new(params[cname][:advanced_data_hash], current_context, true).to_system_format : nil
    end

    def export_permittable_keys
      (cname == 'change') ? Itil::ApiItilConstants::ADVANCED_EXPORT_FIELDS : Itil::ApiItilConstants::EXPORT_FIELDS
    end
  end
end
