class ErrorHelper
  class << self
    def format_error(errors, meta = {})
      if errors.is_a?(ActiveModel::Errors)
        errors.each_with_object([]) do |error, formatted_errors|
          error_val = error.options[:message]
          error_val = error_val.is_a?(Proc) ? error_val.call : (error_val || error.type)
          formatted_errors << bad_request_error(error.attribute, error_val, { error.attribute => error.options })
        end
      else
        errors.to_h.each_with_object([]) do |(att, val), formatted_errors|
          option = meta
          if ParamsHelper.hash_like?(val)
            option = val
            val = val[:message]
          end
          formatted_errors << bad_request_error(att, val.is_a?(Array) ? val.first.to_sym : val.to_sym, option)
        end
      end
    end

    def find_http_error_code(errors) # returns most frequent error in an array
      errors.map(&:http_code).group_by { |i| i }.max { |x, y| x[1].length <=> y[1].length }[0]
    end

    def bad_request_error(att, val, meta)
      BadRequestError.new(att, val, meta)
    end

    # couldn't use dynamic forms/I18n for AR attributes translation as it may have an effect on web too.
    def rename_error_fields(fields = {}, item)
      if item.errors
        fields_to_be_renamed = fields.select { |f| item.errors.include?(f) } # ActiveModel::Errors object can respond to symbol and string, when accessed through [].
        fields_to_be_renamed.each_pair do |model_field, api_field|
          next if model_field == api_field
          item.errors.where(model_field).each do |error|
            item.errors.add(api_field, error.type, **error.options)
          end
          item.errors.delete(model_field)
        end
      end
    end

    def concat_messages(fields = {}, item)
      if item.errors
        fields_to_be_concatenated = fields.select { |f| item.errors[f].present? }
        fields_to_be_concatenated.each do |field|
          error_message = item.errors.messages[field.to_sym].join(',')
          item.errors.delete(field.to_sym)
          item.errors.add(field.to_sym, error_message)
        end
      end
    end

    def rename_keys(mappings, fields_hash)
      return if fields_hash.blank?
      fields_hash.keys.each { |k| fields_hash[sym_key_lookup(mappings, k).to_sym] = fields_hash.delete(k) if sym_key_lookup(mappings, k) }
      # fields_hash will have both symbols and strings
    end

    def sym_key_lookup(hash, key)
      hash[key] || hash[key.to_s]
    end

    def build_error_response(errors)
      errors.each_with_object([]) do |error, result|
        h = { field: error.field, message: error.message, code: error.code }
        h.merge!(nested_field: "#{error.field}.#{error.nested_field}") if error.nested_field
        h[:meta] = error.meta if error.meta.present?
        result << h
      end
    end

    # sample output error_msg:
    # { "errors":[{ "code":"violated_closure_rules", "description":{ "check_ticket_time_tracker":"A time entry should be added", "check_ticket_resolution_notes":"Resolution note is added", "check_post_incident_report_is_published":"Post incident report is published", "check_child_tickets_closed":"All child tickets should be Closed" }, "message":"Closure rules violated" }]}
    def construct_error_message_for_private_api(error_code, message, error_descr_arrofhash)
      error_msg = { errors: [code: error_code, message: message, description: {}] }
      error_descr_arrofhash.each do |err|
        err.each do |title, msg|
          error_msg[:errors][0][:description][title] = msg
        end
      end
      error_msg
    end
  end
end
