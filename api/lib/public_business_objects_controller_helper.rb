# frozen_string_literal: true
module PublicBusinessObjectsControllerHelper
  include Itil::BusinessObject::BoConstants

  LOOKUP_KEYS = [:id, :value]

  USER_LOOKUP_SOURCES = LOOKUP_SOURCE.map { |ls| ls[:id] if ls[:mod].eql?('User') }.compact

  private

  # rubocop:disable Metrics/AbcSize
  def get_public_update_params(lego_record)
    update_params = params.dig(cname, :data) || {}

    update_params[:bo_display_id] = params[:record_id].to_i

    update_params = resolve_dropdown_values(update_params)
    return unless update_params

    update_params = params_hash(update_params)
    update_params.merge!(lego_record.data) { |_k, n, _e| n }

    return unless valid_lookup_values?(update_params) && valid_dep_dd_values?(update_params)
    update_params
  end
  # rubocop:enable Metrics/AbcSize

  # :resolve_dropdown_values converts the UI label values of drodown fields into internal IDs as stored in LEGO
  # This method is used during filter records call as well to transform the dropdown values in the query string
  # returns nil if it encounters an invalid dropdown value

  # regex used to identify the field name and the level of dropdown in case of dependent dropdowns
  #     /^                        -  match start of string
  #       (?<name>                -  start captured group :name
  #         .*?                   -  match any character lazily
  #       )                       -  end captured group :name
  #       (                       -  start uncaptured group
  #         _dd(?<dd_level>       -  start caputured group :dd_level
  #             [1-9]             -  match any number from 1-9
  #       )                       -  end caputured group :dd_level
  #       )?                      -  end uncaptured group (may not be present)
  #       (?<operator>            -  start caputured group :operator
  #         \\[.*\\]              -  match any length of any character enclosed in []
  #       )?                      -  end caputured group :operator (may not be present)
  #     $/                        -  match end of string

  # eg. of strings that will be matched 'service_item_ddd_dd1', 'ticket_urgency_dd[lt]' etc.

  # rubocop:disable Style/StringLiterals, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  # :resolve_dropdown_values will convert ids to UI labels when inverse is true and UI labels to ids when inverse is false
  def resolve_dropdown_values(params, inverse = false)
    field_names = []
    dropdown_fields = get_lego_entity.fields.each_with_object({dd: {}, dep_dd: {}}) do |field, output|
      field_names << field.name
      next unless visible_field?(field)

      output[:dd][field.name] = field if dropdown_field?(field) && !field.type.eql?('DROPDOWN')

      if dd_field?(field)
        output[:dep_dd][field.name] = field
        field.fields.each { |f| field_names << f.name }
      end
    end

    params.each do |key, value|
      name_format = Regexp.new("^(?<name>.*?)(_dd(?<dd_level>[1-9]))?(?<operator>\\[.*\\])?$")
      match_res = key.match(name_format)

      # check for invalid fields in params
      set_error(errors: [{name: match_res[:name], message: I18n.t('validation.field_invalid')}]) and return unless field_names.include?(match_res[:name])
      next unless value

      fld = dropdown_fields.dig(:dd, match_res[:name]) || ( match_res[:dd_level].present? && dropdown_fields.dig(:dep_dd, match_res[:name]) )
      next unless fld

      resolved_value = dd_resolver.resolve_value(fld, value, level: match_res[:dd_level], inverse: inverse)
      set_error(dd_resolver.errors) and return unless resolved_value

      params[key] = resolved_value
    end
  end
  # rubocop:enable Style/StringLiterals, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def valid_dep_dd_values?(params)
    dep_dd_fields = get_lego_entity.fields.each_with_object({}) do |field, output|
      output[field.name] = field if visible_field?(field) && dd_field?(field)
    end

    dep_dd_fields.each do |_fn, f|
      value_hash = f.fields.each_with_object({}) { |sf, o| o[sf.name] = params[sf.name] }
      res = dd_resolver.valid_dep_dd?(f, value_hash)
      set_error(dd_resolver.errors) and return false unless res
      params.merge!(res)
    end
    true
  end

  def valid_lookup_values?(update_params)
    lookup_fields = get_lego_entity.fields.each_with_object({}) do |field, output|
      output[field.name] = field if visible_field?(field) && (autocomplete_field?(field) || relationship_field?(field))
    end

    lookup_fields.each do |fn, f|
      next unless update_params[fn] && params.dig(cname, :data, fn).present?
      res = dd_resolver.valid_lookup?(f, update_params[fn])
      set_error(dd_resolver.errors) and return false unless res.present?
      update_params[fn] = res
    end
    true
  end

  def get_lego_entity
    @le ||= load_entity(@item.lego_entity_id)
  end

  def dd_resolver
    @ddr ||= Itil::BusinessObject::DropdownValueResolver.new(get_lego_entity)
  end

  def process_record_response(data)
    # convert ids to UI labels before sending response
    resolve_dropdown_values(data, true)
    meta_field_names = META_FIELDS.pluck(:name)
    # remove the section field name which is always null and sort the response by field name
    fn_to_remove = get_lego_entity.fields.select { |f| dd_field?(f) || !(f.visible || meta_field_names.include?(f.name)) }.map(&:name)

    filtered_list = data.select { |k, _| fn_to_remove.exclude?(k.to_s) }

    filtered_list.each do |k, v|
      fld = get_lego_entity.fields.detect { |f| f.name.eql?(k.to_s) }
      if v.class.eql?(Hash)
        src_id = fld.field_options['source_id']

        v[:value] = "#{v[:value]} <#{v[:email]}>" if USER_LOOKUP_SOURCES.include?(src_id.to_i) && v[:email].present?

        filtered_list[k] = v.select { |ik, _iv| LOOKUP_KEYS.include?(ik) }
      elsif Account.current.co_lookup_field_type? && fld.present? && relationship_field?(fld) && v.present?
        if fld.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:custom_object].to_s) && v.is_a?(String)
          lego_record = load_record(v, fld.related_entity_id)
          filtered_list[k] = lego_record.data[:bo_display_id] if lego_record.present?
        else
          filtered_list[k] = v.to_s
        end
      end
    end

    filtered_list.sort_by { |k, _| k.to_s }.to_h
  end

  def format_record_error(error)
    # error format from the Lego::LegoRecord model
    if (error.is_a?(Hash)) && (msg = error.dig(:entity_record)&.first).present?
      { error: msg }
    else
      { error: { errors: [{message: I18n.t('common.something_went_wrong')}] } }
    end
  end

  def set_error(data)
    # following the same format used by LEGO for consistency
    @error = {error: data}
  end
end
