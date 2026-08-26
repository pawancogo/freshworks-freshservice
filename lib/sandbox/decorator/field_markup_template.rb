# frozen_string_literal: true

class Sandbox::Decorator::FieldMarkupTemplate
    include Sandbox::Handler::DiffDecorator
    include Sandbox::Utils
    include Sandbox::Constants

    META_HASH_KEYS = %i(placeholder helptext level2_placeholder level3_placeholder visible_in_approvals_page populate_users)
    TICKET_META_KEYS = %i(visible_in_approvals_page)
    TICKET_FIELD_OPTIONS = %i(conditions)

    def decorate_data(diff)
      case @field_model
      when TICKET_FIELD_MODEL.underscore.to_sym
        decorate_field(diff, TICKET_FIELD_MODEL)
      when ITIL_FIELD_MODEL.underscore.to_sym
        decorate_field(diff, ITIL_FIELD_MODEL)
      when HELPDESK_SECTION_MODEL.underscore.to_sym
        nest_section_under_tickets(diff)
      end
      diff
    end

    private

    def decorate_field(diff, model)
      itil_model = model.underscore.to_sym
      model_data = diff.delete(itil_model)
      model_data.each do |operation_type, file_info|
        file_info.each do |file_name, data|
          next unless data.present?
          id = get_id_from_file(file_name.to_s)
          if operation_type.eql?(OPERATION_DELETED)
            model_class = itil_model.eql?(TICKET_FIELD_MODEL.underscore.to_sym) ? TICKET_FIELD_MODEL : data[:type]
          elsif itil_model.eql?(ITIL_FIELD_MODEL.underscore.to_sym)
            item = Account.current.itil_fields.find_by(id: id)
            next if Workspace.multi_workspace_mode? && item.workspace_id != Workspace.current.display_id
            decorate_itil_field(id, item, data, operation_type)
            model_class = item.type
          elsif itil_model.eql?(TICKET_FIELD_MODEL.underscore.to_sym)
            item = Account.current.ticket_fields.find_by(id: id)
            next if item.blank? # in case global field deleted for mapping item is nil
            next if Workspace.multi_workspace_mode? && item.workspace_id != Workspace.current.display_id && item.field_type != 'default_ticket_type'
            decorate_ticket_field(id, data, operation_type)
            model_class = TICKET_FIELD_MODEL
          end
          next unless model_class.present?
          model = model_class.underscore.to_sym
          diff[model] ||= {}
          diff[model][operation_type] ||= {}
          diff[model][operation_type][file_name] = data
        end
      end
    end

    def decorate_itil_field(id, item, data, operation_type)
      item = Account.current.itil_fields.find_by(id: id)
      if item.is_a?(Itil::ChangeField) || item.is_a?(Itil::ChangeAnalysisField)
        changes = data.delete(:field_options)
        if changes.present? && [OPERATION_MODIFIED, OPERATION_CONFLICT].include?(operation_type)
          if Itil::ChangeConstants::FIELD_TYPES_FOR_CUSTOMIZABLE_CHOICES.include?(item.field_type)
            type_changes = handle_option_changes(changes, item.field_type)
            data[:change_types] = type_changes if type_changes.present?
          end
          meta_changes = handle_meta_changes(changes)
          data.merge!(meta_changes) if meta_changes.present?
        end
      elsif [OPERATION_MODIFIED, OPERATION_CONFLICT].include?(operation_type)
        meta_changes = handle_field_options_changes(data.delete(:field_options))
        data.merge!(meta_changes) if meta_changes.present?
      end
      data
    end

    def decorate_ticket_field(id, data, operation_type)
      item = Helpdesk::TicketField.find_by(id: id, account_id: Account.current.id)
      changes = data.delete(:field_options)
      if changes.present?
        if Helpdesk::TicketField::CUSTOMIZABLE_DEFAULT_FIELD_CHOICES.include?(item.name)
          diff_field_options = {}
          diff_field_options[:agent_choices] = handle_ticket_options(changes, "agent_choices", item.name) unless Account.current.v2_prod?
          diff_field_options[:requester_choices] = handle_ticket_options(changes, "requester_choices", item.name) unless Account.current.v2_prod?
          data[:customized_ticket_options] = diff_field_options if diff_field_options.present?
        end
        if [OPERATION_MODIFIED, OPERATION_CONFLICT].include?(operation_type)
          meta_changes = handle_ticket_meta_changes(changes) if changes.is_a?(Array)
          data.merge!(meta_changes) if meta_changes.present?
        end
      end
      data
    end

    def nest_section_under_tickets(diff)
      section_model = HELPDESK_SECTION_MODEL.underscore.to_sym
      nest_child_under_parent(diff, section_model, TICKET_FIELD_MODEL.underscore.to_sym) if diff[section_model].present?
    end

    def handle_meta_changes(changes)
      return handle_field_options_changes(changes) unless Account.current.v2_prod?
      diff_details = {}
      prod_values = {}
      if changes[0].present?
        prd_val = begin
                    JSON.load(changes[0]) || {}
                  rescue => e
                    {}
                  end
        prod_values = prd_val.deep_symbolize_keys[:meta] unless prd_val.empty?
      end
      sb_values = {}
      if changes[1].present?
        sb_val = begin
                    JSON.load(changes[1]) || {}
                  rescue => e
                    {}
                  end
        sb_values = sb_val.deep_symbolize_keys[:meta] unless sb_val.empty?
      end
      sb_values ||= {}
      prod_values ||= {}
      META_HASH_KEYS.each do |k|
        next if [:populate_users, :visible_in_approvals_page].include?(k) && prod_values[k].nil? && sb_values[k].eql?(false)
        diff_details[k] = [prod_values[k], sb_values[k]] unless prod_values[k].eql?(sb_values[k])
      end
      TICKET_FIELD_OPTIONS.each do |key|
        prod_val = (prod_values.dig(key).nil? ? false : prod_values.dig(key))
        sand_val = (sb_values.dig(key).nil? ? false : sb_values.dig(key))
        diff_details[key] = [prod_val, sand_val] unless prod_val.eql?(sand_val)
      end
      handle_field_options_changes(diff_details)
    end

    def handle_field_options_changes(changes)
      return {} if changes.blank?
      {field_options: I18n.t('js_translations.sandbox.fields.update')}
    end

    # rubocop:disable Metrics/CyclomaticComplexity
    # rubocop:disable Metrics/PerceivedComplexity
    def handle_option_changes(changes, field_type)
      diff_details = {}
      value = case(field_type.to_sym)
                when :default_change_type
                  Itil::ChangeConstants.change_type_details
                when :default_priority
                  Itil::ChangeConstants.priority_hash
                when :default_impact
                  Itil::ChangeConstants.impact_hash
                when :default_risk
                  Itil::ChangeConstants.risk_hash
              end
      choice_values = JSON.load(changes[0]).deep_symbolize_keys if changes[0].present?
      old_values = ( choice_values && choice_values.key?(:choices) && choice_values[:choices].present? ) ? choice_values[:choices] : value
      new_values = JSON.load(changes[1]).deep_symbolize_keys[:choices]
      new_values.each do |new_value|
        old_value = old_values&.detect { |old_value| new_value[:option_id] == old_value[:option_id] } || {}
        changes = {}
        changes[:value] = [old_value[:value], new_value[:value]] if old_value[:value] != new_value[:value]
        changes[:enabled] = [old_value[:enabled], new_value[:enabled]] if old_value[:enabled] != new_value[:enabled] && field_type.eql?("default_change_type")
        if changes.present?
          diff_details[OPERATION_MODIFIED] ||= {}
          diff_details[OPERATION_MODIFIED][old_value[:value].to_sym] ||= {}
          diff_details[OPERATION_MODIFIED][old_value[:value].to_sym] = changes
        end
      end
      diff_details
    end
    # rubocop:disable Metrics/CyclomaticComplexity
    # rubocop:disable Metrics/PerceivedComplexity

    def handle_ticket_meta_changes(changes)
      return handle_field_options_changes(changes) unless Account.current.v2_prod?
      meta_diff_hash = {}
      prod = changes[0] || {}
      sandbox = changes[1] || {}
      TICKET_META_KEYS.each do |key|
        prod_val = (prod.dig(:meta, key).nil? ? false : prod.dig(:meta, key))
        sand_val = (sandbox.dig(:meta, key).nil? ? false : sandbox.dig(:meta, key))
        meta_diff_hash[key] = [prod_val, sand_val] unless prod_val.eql?(sand_val)
      end
      TICKET_FIELD_OPTIONS.each do |key|
        prod_val = (prod.dig(key).nil? ? false : prod.dig(key))
        sand_val = (sandbox.dig(key).nil? ? false : sandbox.dig(key))
        meta_diff_hash[key] = [prod_val, sand_val] unless prod_val.eql?(sand_val)
      end
      handle_field_options_changes(meta_diff_hash)
    end

    def handle_ticket_options(changes, choice, name)
      diff_details = {}
      const_values = TicketConstants.const_get("#{name.upcase}_NAMES_BY_KEY")
      old_values = (changes[0].present? && changes[0][choice.to_sym].present?) ? changes[0][choice.to_sym] : []
      new_values = (changes[1].present? && changes[1][choice.to_sym].present?) ? changes[1][choice.to_sym] : []
      const_values.each do |id, _value|
        old_value = old_values.detect { |i| i[:option_id] == id }.present? ? old_values.detect { |i| i[:option_id] == id }[:value] : I18n.t(const_values[id])
        new_value = new_values.detect { |i| i[:option_id] == id }.present? ? new_values.detect { |i| i[:option_id] == id }[:value] : I18n.t(const_values[id])
        diff_details[old_value.to_sym] = [old_value, new_value] if old_value != new_value
      end
      diff_details
    end
end
