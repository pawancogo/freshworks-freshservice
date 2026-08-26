# frozen_string_literal: true
module OffboardingTicketHelper
  include Offboarding::Constants

  def mapped_asset_sw_data?(template, key)
    template.template_data["#{key}_data"].present? || template.send("#{key}_template?")
  end

  def fetch_valid_softwares
    (@user_softwares&.[](:filter_by_status_code) || {}).keys + (@user_softwares&.[](:all_other_softwares) || {}).keys
  end

  def replace_placeholders (subject, template, group_or_sw_name = nil)
    group_or_sw_name = "#{group_or_sw_name}" if group_or_sw_name.present?
    subject = subject.gsub(ASSET_PLACEHOLDER, group_or_sw_name.to_s) if template.asset_template? && subject.include?(ASSET_PLACEHOLDER)
    subject = subject.gsub(SW_PLACEHOLDER, group_or_sw_name.to_s) if template.software_template? && subject.include?(SW_PLACEHOLDER)
    render_placeholders_with_fallback(subject, @offboarding_request.placeholders_hash)
  end

  def validate_sw_filtered_list(sw_list, sw_id)
    sw_list.is_a?(Hash) && sw_list.key?(sw_id.to_i)
  end

  def asset_group_name(tkt_group_id, group_id)
    return tkt_group_id, '' if group_id.eql?('0')
    tkt_group_id = group_id.to_i
    return tkt_group_id, @groups[tkt_group_id]
  end

  def checklist_item_ws_id(check_list_entry, options)
    check_list_entry.asset_template? ? options[:ws_id] : check_list_entry.template_data.dig(:custom_data, :workspace_id)
  end

  def active_second_stakeholder_id(form)
    (@account.employee_offboarding_form.eof_ticket_flag(:active_stakeholder_id) != INITIATOR) ? form.active_users.find { |actor| actor[:id] != INITIATOR }[:id] : INITIATOR
  end

  def get_form_data(asset_or_sw_present, form_data)
    asset_or_sw_present ? form_data : ({'common_fields' => form_data['common_fields']})
  end

  def managed_by_groups?(template)
    template.template_data.dig(:custom_data, :managed_by_groups)
  end

  def handle_sw_status(template)
    @offboarding_request.software_enabled? ? process_sw_data(template) : process_sw_disabled(template)
  end
end
