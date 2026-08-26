# frozen_string_literal: true
module ItilWebhook
  class PushToCentral < FreshpipeServices::PushToCentral
    attr_accessor :current_obj, :parent_obj, :data_payload

    EXCLUSION_UPDATE_FIELDS = %w[flexifield_changes non_filterable_tf_changes multi_select_changes].freeze

    def initialize
      super(nil)
      @current_all_field_hash_list = nil
    end

    def get_service_handler(_payload_type, jsonified_payload)
      super(:central_v2, jsonified_payload)
    end

    def jsonified_payload
      Blueprinter.configuration.jsonify(payload)
    end

    def perform_bulk(bulk_args)
      @payload = build_payload(bulk_args)
      return if @payload[:payload][:data_payload].blank?
      webhook_ids = Workspace.current.webhooks_from_cache[bulk_args[:event_full_type]]
      ItilWebhook::Webhook.where(id: webhook_ids, account_id: Account.current.id,
                                 workspace_id: Workspace.current.display_id).each do |webhook|
        perform(inject_webhook_secret_in_payload(webhook))
      end
    end

    def inject_webhook_secret_in_payload(webhook)
      data_payload_meta = {}
      data_payload_meta[:checksum] = generate_checksum(@payload[:payload][:data_payload], webhook.secret) if webhook.secret.present?
      data_payload_meta[:payload_subtype] = webhook.payload_subtype if webhook.payload_subtype.present?
      data_payload_meta[:webhook_unique_key] = webhook.webhook_unique_key
      data_payload_meta[:uuid] = "#{@payload[:payload][:event_uuid]}_#{webhook[:id]}"
      @payload[:payload].merge!(data_payload_meta)
      @payload[:skip_payload_building] = true
      @payload
    end

    def build_payload(params)
      options = {}
      options[:payload] = { event_uuid: params[:event_uuid],
                            data_payload: build_data_payload(params) }
      options[:payload_type] = params[:payload_type]

      @payload = CentralBlueprint.render_as_hash(options, view: :whaas)
    end

    def build_data_payload(params)
      data_payload = {}
      set_current_object(params)
      return data_payload if current_obj.blank? # #case where object is destroyed and msg was in queue for being processed
      set_parent_object(params)

      data_payload[:id] = get_id_of(current_obj)
      inject_parent_prop_id(data_payload, parent_obj) if parent_obj.present?
      data_payload[:object] = {}
      inject_object_props_in(data_payload, current_obj)
      inject_object_props_in(data_payload, parent_obj)
      data_payload[:updates] = get_updates(params[:update_params], params[:processing_needed_for_update], current_obj) unless params[:payload_type].include?('create')

      HashUtil.deep_sort(data_payload)
    end

    def get_id_of(obj)
      obj.respond_to?(:display_id) ? obj.display_id : obj.id
    end

    def inject_parent_prop_id(data_payload, parent_obj)
      target = "#{get_demodulize_key(parent_obj)}_id"
      data_payload[target.to_sym] = get_id_of(parent_obj)
    end
    def inject_object_props_in(data_payload, obj)
      return if obj.blank?
      data_payload[:object][get_demodulize_key(obj)] =
        obj.webhook_blueprint.render_as_hash(obj, view: obj.webhook_view)
    end

    def get_demodulize_key(obj)
      obj.convert_class_name_to_demodulized_simple(obj.class.name)
    end

    def set_current_object(params)
      klass = ActiveRecord::Base.const_get(params[:cls_name])
      @current_obj = klass.find_by(id: params[:id])
    end

    def set_parent_object(params)
      return unless params[:parent_cls_name].present? && params[:parent_id].present?
      parent_klass = ActiveRecord::Base.const_get(params[:parent_cls_name])
      @parent_obj = parent_klass.find_by(id: params[:parent_id])
    end

    def get_updates(update_params, processing_needed_for_update, current_obj)
      return update_params unless processing_needed_for_update

      updates = { custom_fields: {} }
      update_params.each do |key, arr_val|
        next if EXCLUSION_UPDATE_FIELDS.include?(key.to_s)
        processed_key, arr_val = get_processed_key_and_val_for_update(key, current_obj, arr_val)
        target = processed_key.eql?(key) ? updates : updates[:custom_fields]
        target[processed_key] = get_human_friendly_updates(arr_val)
      end
      updates
    end

    def get_processed_key_and_val_for_update(key, current_obj, arr_val)
      @current_all_field_hash_list ||= Workspace.current.try(get_all_fields_method(current_obj))
      return key if @current_all_field_hash_list.blank?
      field = @current_all_field_hash_list.detect do |field|
        pref_col_nam = field.try(:prefered_ff_col)
        col_name = field.try(:column_name)
        [pref_col_nam, col_name].include?(key.to_s)
      end
      key = field.present? ? field.api_name : key
      [key.to_sym, process_updated_values(field, arr_val)]
    end

    def process_updated_values(field, arr_val)
      return arr_val unless field.present? && field.field_type == 'custom_multi_select_dropdown'
      map_of_key_to_choice_val = field.choices.map { |str, num| [num, str] }.to_h
      arr_val.map do |num|
        num.map { |n| map_of_key_to_choice_val[n] }
      end
    end

    def get_demod_class_name(current_obj)
      current_obj.safe_send('convert_class_name_to_demodulized_simple', current_obj.class.name)
    end

    def get_all_fields_method(current_obj)
      cls_name = get_demod_class_name(current_obj)
      "all_#{cls_name}_fields_from_cache"
    end

    def get_human_friendly_updates(arr_val)
      return arr_val unless arr_val.is_a?(Array)
      {
        from: arr_val[0],
        to: arr_val[1]
      }
    end

    def generate_checksum(payload, secret)
      digest = ::OpenSSL::Digest.new('sha256')
      raw_encoded = ::OpenSSL::HMAC.digest(digest, secret, payload.to_json)
      raw_encoded.force_encoding(Encoding::ASCII_8BIT).unpack('H*')[0]
    end
  end
end
