# frozen_string_literal: true
class Ticket::BulkTicketActionsDelegator < BaseDelegator
  include Ticket::TicketDelegatorHelper
  attr_reader :responder_id, :group_id, :department_id, :custom_fields, :category_fields, :user_id, :current_context

  validate :responder_presence, :group_presence, :department_presence, :group_responder_mapping
  validate :validate_default_category_fields, if: -> { category_fields.present? }
  validate :validate_custom_fields, if: -> { custom_fields.present? }
  validate :validate_user_id, if: -> { user_id.present? }

  def initialize(params, options)
    @responder_id = params[:responder_id]
    @group_id = params[:group_id]
    @department_id = params[:department_id]
    @custom_fields = params[:custom_fields]
    @category_fields = options[:category_fields]
    @user_id = params.dig(:reply, :user_id)
    @current_context = options[:current_context]
  end

  private

  def validate_user_id
    errors.add(:user_id, message: :"Must be logged in user") unless user_id == User.current.id
  end

  def validate_default_category_fields
    errors.add(:nested_fields, message: :"Invalid combinations") && return unless category_fields.key?('category') # Incase passing only sub_category or item_category or both
    nested_fields_hash = { 'category' => %w(sub_category item_category) }
    nested_field_choices = ::Ticket::TicketsValidationHelper.default_category_field_choices
    validate_nested_fields(category_fields, nested_fields_hash, nested_field_choices)
  end

  # rubocop:disable Metrics/CyclomaticComplexity,Metrics/PerceivedComplexity,Metrics/AbcSize
  def validate_custom_fields
    custom_dropdown_choices = ::Ticket::TicketsValidationHelper.custom_dropdown_field_choices(current_context: current_context)
    custom_ms_dropdown_choices = ::Ticket::TicketsValidationHelper.custom_multiselect_dropdown_field_choices(current_context: current_context)
    custom_fields.each do |cf_key, cf_value|
      next if cf_value.blank?
      if custom_dropdown_choices.key?(cf_key) # for custom dropdown box
        errors.add("#{cf_key}", message: :"Invalid Value") unless custom_dropdown_choices[cf_key].include?(cf_value)
      elsif custom_ms_dropdown_choices.key?(cf_key) # for custom multi select dropdow box
        errors.add("#{cf_key}", message: :"Invalid Value") unless (cf_value.reject(&:blank?) - custom_ms_dropdown_choices[cf_key]).blank?
      end
    end
    # for custom nested fields
    nested_fields_hash = current_context.nested_fields_from_cache.each_with_object({}) { |f, h| h[f.name] = f.nested_ticket_fields.map(&:name) }
    nested_field_choices = ::Ticket::TicketsValidationHelper.custom_nested_field_choices(current_context: current_context)
    validate_nested_fields(custom_fields, nested_fields_hash, nested_field_choices)
  end

  def validate_nested_fields(args, nested_fields_hash, nested_field_choices)
    nested_fields_hash.each do |l1_name, l2_or_l3_names|
      if args.key?(l1_name)
        # for level 1
        l1_choices = nested_field_choices[l1_name]
        l1_sel_val = args[l1_name]
        errors.add(l1_name, message: :"Invalid Value") && next if l1_sel_val.present? && !l1_choices.key?(l1_sel_val)
        # assigning the level 2 nested field name
        l2_name = l2_or_l3_names[0]
        # for level 2
        next if l2_name.nil?
        verified_l2 = false
        if args.key?(l2_name)
          l2_choices = l1_choices[l1_sel_val]
          l2_sel_val = args[l2_name]
          errors.add(l2_name, message: :"Invalid Value") && next if l2_sel_val.present? && !l2_choices.key?(l2_sel_val)
          verified_l2 = true
        end
        # assigning the level 3 nested field name
        l3_name = l2_or_l3_names[1]
        # for level 3
        next if l3_name.nil?
        if args.key?(l3_name)
          errors.add(l2_name, message: :"Missing field") && next unless verified_l2 # Incase passing only level 1 & level 3
          l3_choices = l2_choices[l2_sel_val] if l2_choices
          l3_sel_val = args[l3_name]
          errors.add(l3_name, message: :"Invalid Value") if l3_sel_val.present? && !l3_choices&.include?(l3_sel_val)
        end
      end
    end
  end
end
