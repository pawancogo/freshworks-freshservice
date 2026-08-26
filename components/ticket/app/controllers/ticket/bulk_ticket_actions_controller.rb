# frozen_string_literal: true
class Ticket::BulkTicketActionsController < Ticket::ApplicationController
  include Ticket::ApiTicketHelper
  include GettingStarted::AccountOnboardingConcern

  skip_before_action :load_object
  before_action :can_edit_ticket?, :validate_params, :sanitize_params, :load_objects_for
  after_action :save_onboarding_progress, only: [:update_multiple], if: -> { (params[:status] == ::Ticket::TicketField::TicketStatus::RESOLVED || params[:status] == ::Ticket::TicketField::TicketStatus::CLOSED ) && can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def update_multiple
    @response_data = ::Ticket::UpdateMultiple.call(params[cname], @items, { unprivileged_ids: @unprivileged_ids, bulk_reply: can_bulk_reply? })
    render '/response', status: @response_data.delete(:status)
  end

  private
  
    def nscname
      "bulk_ticket_action"
    end

  def scoper
    to_include = (params[cname].key?(:responder_id) || params[cname].key?(:group_id)) ? {group: :agent_groups} : nil
    current_account.tickets.includes(to_include)
  end

  # rubocop:disable Metrics/AbcSize
  def validate_params
    tkt_fields = current_context.active_ticket_fields_from_cache.select { |x| %w(dropdown_blank text paragraph).include?(x.dom_type) }
    @name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(tkt_fields) # it returns like {:field_name_account_id => :field_name}
    # Should not allow any key value pair inside custom fields hash if no custom fields are available for account.
    custom_fields = @name_mapping.empty? ? [nil] : @name_mapping.values
    bulk_action_fields = [:ids, :source, :status, :impact, :priority, :group_id, :responder_id, :department_id, :category, :sub_category, :item_category, :tags, :custom_fields, urgency: {}]

    if params[cname][:urgency].nil? || !ParamsHelper.hash_like?(params[cname][:urgency])
      urgency_field = [:urgency]
    else
      urgency_field = [urgency:{}]
    end
    if params[cname][:reply].is_a?(String)
      field = bulk_action_fields | [:reply] | urgency_field | [custom_fields: custom_fields]
    else
      bulk_action_reply_fields = [:body, :user_id, :attachments, :shared_attachments, cloud_file_attachments: [:name, :link, :provider]]
      field = bulk_action_fields | urgency_field | [custom_fields: custom_fields] | [reply: bulk_action_reply_fields]
    end
    field |= Ticket::ApiTicketConstants::WORKSPACE_FIELD
    params[cname] = params[cname].permit(*field)
    params[cname].reject! { |k, v|  v.blank? && !(k.eql?('sub_category') || k.eql?('item_category')) } # if category alone is changed we need to nullify sub_caetgory and item_category.
    bulk_action_validation = Ticket::BulkTicketUpdatesValidation.new(params[cname])
    render_custom_errors(bulk_action_validation, true) unless bulk_action_validation.valid?
  end
  # rubocop:enable Metrics/AbcSize

  def sanitize_params
    if params[cname][:custom_fields].present?
      # to append the account_id at end of each custom fields
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert)
      convert_multi_select_values_to_ids
    end
    params[cname].delete(:workspace_id) if params[cname][:workspace_id].present?
    bulk_action_delegator = Ticket::BulkTicketActionsDelegator.new(params[cname], { category_fields: category_fields_hash, current_context: current_context })
    render_custom_errors(bulk_action_delegator) && return unless bulk_action_delegator.valid?
    ParamsHelper.assign_and_clean_params({custom_fields: :custom_field}, params[cname])
  end

  # currently id to value needed only for multiselect fields
  def convert_multi_select_values_to_ids
    ms_fields = current_context.ticket_multi_select_fields_from_cache
    params[cname][:custom_fields].each do |field, value|
      ms_field = ms_fields[field]
      next if ms_field.nil?
      choices = ParamsHelper.field_choices('Helpdesk::Ticket', ms_field)
      value = value.is_a?(Array) ? value : []
      params[cname][:custom_fields][field] = value.each_with_object([]) { |val, arr| arr << (val.blank? ? '' : (choices[val] || -1)) }
    end
  end

  def category_fields_hash
    ::Ticket::ApiTicketConstants::DEFAULT_CATEGORY_FIELDS.each_with_object({}) { |k, h| h[k.to_s] = params[cname][k] if params[cname].key?(k) }
  end

  def set_custom_errors(item)
    ErrorHelper.rename_error_fields(@name_mapping, item)
  end

  def can_bulk_reply?
    params[cname].dig(:reply, :body).present? && privilege?(:reply_ticket)
  end

  # In bulk actions you can reply even if you do not have edit_ticket_properties
  # So, with the bulk reply request if you pass the ticket params via API
  # then ticket will also updated along with reply and to avoid that using below check
  def can_edit_ticket?
    access_denied if !bulk_reply_action_only? && !privilege?(:edit_ticket_properties)
  end
end
