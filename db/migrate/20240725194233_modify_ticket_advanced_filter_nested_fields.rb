# frozen_string_literal: true
class ModifyTicketAdvancedFilterNestedFields < ActiveRecord::Migration[5.2]
  shard :all

  class << self
    def up
      AccountIterator.each(joins: :subscription) do |account|
        # custom_nested_fields example: { 'category_custom' => ['sub_category_custom', 'item_category_custom'] }
        custom_nested_fields = Helpdesk::TicketField.where(account_id: account.id).nested_fields.includes([:nested_ticket_fields, :flexifield_def_entry]).each_with_object({}) do |nf, nf_hash|
          nf_hash[nf.name] = nf.nested_fields.pluck(:name)
        end
        custom_nested_fields['category'] = ['sub_category', 'item_category'] if account.features_included?(:default_category)
        next if custom_nested_fields.empty?
        nested_filter_names = custom_nested_fields.keys # example: ['category_custom', 'category']
        adv_filters = account.ticket_filters.where("data like '%any:%' OR data like '%all:%'")
        next if adv_filters.empty?
        adv_filters.each do |adv_filter|
          current_data = adv_filter.data.deep_dup
          qh_modified = false
          adv_filter.data[:advanced_data_hash].each do |match_cond, conditions|
            conditions.each do |cond|
              filter_name = cond['ff_name'].eql?('default') ? cond['condition'] : cond['ff_name']
              if nested_filter_names.include?(filter_name)
                alter_current_data(current_data, match_cond, filter_name, custom_nested_fields)
                qh_modified = true
              end
            end
          end
          if qh_modified
            adv_filter.advanced_query_hash = current_data[:advanced_data_hash]
            adv_filter.save!
          end
        end
      end
    end

    def down
      AccountIterator.each(joins: :subscription) do |account|
        # custom_nested_fields example: { 'category_custom' => ['sub_category_custom', 'item_category_custom'] }
        custom_nested_fields = Helpdesk::TicketField.where(account_id: account.id).nested_fields.includes([:nested_ticket_fields, :flexifield_def_entry]).each_with_object({}) do |nf, nf_hash|
          nf_hash[nf.name] = nf.nested_fields.pluck(:name)
        end
        custom_nested_fields['category'] = ['sub_category', 'item_category'] if account.features_included?(:default_category)
        next if custom_nested_fields.empty?
        nested_filter_names = custom_nested_fields.keys # example: ['category_custom', 'category']
        adv_filters = account.ticket_filters.where("data like '%any:%' OR data like '%all:%'")
        next if adv_filters.empty?
        adv_filters.each do |adv_filter|
          current_data = adv_filter.data.deep_dup
          qh_modified = false
          adv_filter.data[:advanced_data_hash].each do |match_cond, conditions|
            conditions.each do |cond|
              filter_name = cond['ff_name'].eql?('default') ? cond['condition'] : cond['ff_name']
              if nested_filter_names.include?(filter_name)
                restore_to_old_data(current_data, match_cond, filter_name, custom_nested_fields)
                qh_modified = true
              end
            end
          end
          if qh_modified
            adv_filter.advanced_query_hash = current_data[:advanced_data_hash]
            adv_filter.save!
          end
        end
      end
    end

    def alter_current_data(current_data, match_cond, filter_name, custom_nested_fields)
      nested_level_conditions = current_data[:advanced_data_hash][match_cond].select { |cond| custom_nested_fields[filter_name].include?(cond['condition']) || custom_nested_fields[filter_name].include?(cond['ff_name']) }
      return unless nested_level_conditions.present?
      parent_condition = current_data[:advanced_data_hash][match_cond].select { |cond| [cond['condition'], cond['ff_name']].include?(filter_name) }.first
      parent_condition['nested_fields'] = nested_level_conditions
      nested_level_conditions.each { |nlc| current_data[:advanced_data_hash][match_cond].delete(nlc) }
    end

    def restore_to_old_data(current_data, match_cond, filter_name, custom_nested_fields)
      parent_condition = current_data[:advanced_data_hash][match_cond].select { |cond| [cond['condition'], cond['ff_name']].include?(filter_name) }.first
      return unless parent_condition['nested_fields'].present?
      nested_level_conditions = parent_condition.delete('nested_fields')
      current_data[:advanced_data_hash][match_cond] += nested_level_conditions
    end
  end
end
