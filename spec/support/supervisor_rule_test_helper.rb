# frozen_string_literal: true

module SupervisorRuleTestHelper
  # frozen_string_literal: true

  TICKET_FIELDS = [{ name:  'requester', api_name:  'requester', prefered_ff_col:  nil, id:  1 },
                   { name:  'subject', api_name:  'subject', prefered_ff_col:  nil, id:  2 },
                   { name:  'source', api_name:  'source', prefered_ff_col:  nil, id:  3 },
                   { name:  'ticket_type', api_name:  'type', prefered_ff_col:  nil, id:  13 },
                   { name:  'major_incident_type_1', api_name:  'major_incident_type', prefered_ff_col:  nil, id:  18 },
                   { name:  'business_impact_1', api_name:  'business_impact', prefered_ff_col:  'cpf_01', id:  19 },
                   { name:  'impacted_locations_1', api_name:  'impacted_locations', prefered_ff_col:  'ctf_02', id:  20 },
                   { name:  'no_of_customers_impacted_1', api_name:  'no_of_customers_impacted', prefered_ff_col:  'ctf_03', id:  21 },
                   { name:  'status', api_name:  'status', prefered_ff_col:  nil, id:  4 },
                   { name:  'urgency', api_name:  'urgency', prefered_ff_col:  nil, id:  5 },
                   { name:  'impact', api_name:  'impact', prefered_ff_col:  nil, id:  6 },
                   { name:  'priority', api_name:  'priority', prefered_ff_col:  nil, id:  7 },
                   { name:  'group', api_name:  'group', prefered_ff_col:  nil, id:  8 },
                   { name:  'agent', api_name:  'assigned_to', prefered_ff_col:  nil, id:  9 },
                   { name:  'department', api_name:  'department', prefered_ff_col:  nil, id:  10 },
                   { name:  'description', api_name:  'description', prefered_ff_col:  nil, id:  11 },
                   { name:  'sub_category', api_name:  'sub-category', prefered_ff_col:  nil, id:  1 },
                   { name:  'item_category', api_name:  'item', prefered_ff_col:  nil, id:  2 },
                   { name:  'category', api_name:  'category', prefered_ff_col:  nil, id:  12 },
                   { name:  'dev_1', api_name:  'dev', prefered_ff_col:  nil, id:  23 },
                   { name:  'this_is_test_1', api_name:  'this_is_test', prefered_ff_col:  nil, id:  24 },
                   { name:  'second_level_1', api_name:  'first_level::second_level', prefered_ff_col:  nil, id:  5 },
                   { name:  'third_level_1', api_name:  'first_level::third_level', prefered_ff_col:  nil, id:  6 },
                   { name:  'first_level_1', api_name:  'first_level', prefered_ff_col:  nil, id:  48 },
                   { name:  'sgtf_1', api_name:  'sgtf', prefered_ff_col:  'ctf_07', id:  49 },
                   { name:  'pgftf_1', api_name:  'pgftf', prefered_ff_col:  'cpf_02', id:  50 },
                   { name:  'ckb_1', api_name:  'ckb', prefered_ff_col:  nil, id:  51 },
                   { name:  'msf_dropdown_1', api_name:  'msf_dropdown', prefered_ff_col:  'mstf_01', id:  52 },
                   { name:  'number_1', api_name:  'number', prefered_ff_col:  nil, id:  53 },
                   { name:  'msf_multi_dropdown_1', api_name:  'msf_multi_dropdown', prefered_ff_col:  'mstf_02', id:  54 },
                   { name:  'lf_dropdown_lookup_1', api_name:  'lf_dropdown_lookup', prefered_ff_col:  'lf_bigint_01', id:  55 },
                   { name:  'msf_mdrpdn_1', api_name:  'msf_mdrpdn', prefered_ff_col:  'mstf_03', id:  56 },
                   { name:  'datef_1', api_name:  'datef', prefered_ff_col:  nil, id:  57 },
                   { name:  'decimal_1', api_name:  'decimal', prefered_ff_col:  nil, id:  58 },
                   { name:  'secondpart_1', api_name:  'firstpart::secondpart', prefered_ff_col:  nil, id:  7 },
                   { name:  'thirdpart_1', api_name:  'firstpart::thirdpart', prefered_ff_col:  nil, id:  8 },
                   { name:  'firstpart_1', api_name:  'firstpart', prefered_ff_col:  nil, id:  59 },
                   { name:  'content_1', api_name:  'content', prefered_ff_col:  nil, id:  60 },
                   { name:  'msf_multipledrpdn_lookup_1', api_name:  'msf_multipledrpdn_lookup', prefered_ff_col:  'mstf_04', id:  61 }]

  PICKLIST_FIELDS = [{ display_id:  1, id:  1, api_name:  'type::incident' },
                     { display_id:  2, id:  2, api_name:  'type::service_request' },
                     { display_id:  3, id:  3, api_name:  'type::case' },
                     { display_id:  4, id:  4, api_name:  'type::query' },
                     { display_id:  5, id:  5, api_name:  'type::issue' },
                     { display_id:  6, id:  6, api_name:  'type::request' },
                     { display_id:  7, id:  7, api_name:  'type::major_incident' },
                     { display_id:  8, id:  8, api_name:  'major_incident_type::full_outage' },
                     { display_id:  9, id:  9, api_name:  'major_incident_type::partial_outage' },
                     { display_id:  10, id:  10, api_name:  'major_incident_type::performance_degradation' },
                     { display_id:  11, id:  21, api_name:  'first_level::category_1' },
                     { display_id:  12, id:  22, api_name:  'first_level::category_1::subcategory_1' },
                     { display_id:  13, id:  23, api_name:  'first_level::category_1::subcategory_1::item_1' },
                     { display_id:  14, id:  24, api_name:  'first_level::category_1::subcategory_1::item_2' },
                     { display_id:  15, id:  25, api_name:  'first_level::category_1::subcategory_2' },
                     { display_id:  16, id:  26, api_name:  'first_level::category_1::subcategory_2::item_1' },
                     { display_id:  17, id:  27, api_name:  'first_level::category_1::subcategory_2::item_2' },
                     { display_id:  18, id:  28, api_name:  'first_level::category_1::subcategory_3' },
                     { display_id:  19, id:  29, api_name:  'first_level::category_2' },
                     { display_id:  20, id:  30, api_name:  'first_level::category_2::subcategory_1' },
                     { display_id:  21, id:  31, api_name:  'first_level::category_2::subcategory_1::item_1' },
                     { display_id:  22, id:  32, api_name:  'first_level::category_2::subcategory_1::item_2' },
                     { display_id:  23, id:  33, api_name:  'msf_dropdown::first_choice' },
                     { display_id:  24, id:  34, api_name:  'msf_dropdown::second_choice' },
                     { display_id:  25, id:  35, api_name:  'msf_dropdown::third_choice' },
                     { display_id:  26, id:  36, api_name:  'msf_multi_dropdown::first_choice' },
                     { display_id:  27, id:  37, api_name:  'msf_multi_dropdown::second_choice' },
                     { display_id:  28, id:  38, api_name:  'msf_multi_dropdown::third_choice' },
                     { display_id:  29, id:  39, api_name:  'msf_mdrpdn::first_choice' },
                     { display_id:  30, id:  40, api_name:  'msf_mdrpdn::second_choice' },
                     { display_id:  31, id:  41, api_name:  'msf_mdrpdn::third_choice' },
                     { display_id:  32, id:  42, api_name:  'firstpart::category_1' },
                     { display_id:  33, id:  43, api_name:  'firstpart::category_1::subcategory_1' },
                     { display_id:  34, id:  44, api_name:  'firstpart::category_1::subcategory_1::item_1' },
                     { display_id:  35, id:  45, api_name:  'firstpart::category_1::subcategory_1::item_2' },
                     { display_id:  36, id:  46, api_name:  'firstpart::category_1::subcategory_2' },
                     { display_id:  37, id:  47, api_name:  'firstpart::category_1::subcategory_2::item_1' },
                     { display_id:  38, id:  48, api_name:  'firstpart::category_1::subcategory_2::item_2' },
                     { display_id:  39, id:  49, api_name:  'firstpart::category_1::subcategory_3' },
                     { display_id:  40, id:  50, api_name:  'firstpart::category_2' },
                     { display_id:  41, id:  51, api_name:  'firstpart::category_2::subcategory_1' },
                     { display_id:  42, id:  52, api_name:  'firstpart::category_2::subcategory_1::item_1' },
                     { display_id:  43, id:  53, api_name:  'firstpart::category_2::subcategory_1::item_2' }]

  TASK_FIELD = { id:  '98410e00-1d90-42f3-b0a2-eeecdc223b42', api_name:  'cf_dropdown', name:  'cf_dropdown' }

  CHOICE_FIELDS = [{ value:  'val1', api_name:  'cf_dropdown::val1', id:  '1' },
                   { value:  'val2', api_name:  'cf_dropdown::val2', id:  '2' },
                   { value:  'val3', api_name:  'cf_dropdown::val3', id:  '3' },
                   { value:  'val4', api_name:  'cf_dropdown::val4', id:  '4' }]

  def convert_to_ticket_obj(field)
    Helpdesk::TicketField.new({
                                name: field[:name],
                                api_name: field[:api_name],
                                prefered_ff_col: field[:prefered_ff_col],
                                id: field[:id]
                              })
  end

  def convert_to_taskfield_obj(field)
    Itil::ItTaskFormField.new({
                                field_options: { im_api_name: field[:api_name] },
                                name: field[:name],
                                id: field[:id],
                              })
  end

  def convert_to_choice_obj(field)
    Itil::ItTaskFormFieldChoice.new({
                                      value: field[:value],
                                      api_name: field[:api_name],
                                      id: field[:id]
                                    })
  end

  def convert_to_picklist_object(field)
    Helpdesk::PicklistValue.new({
                                  api_name: field[:api_name],
                                  id: field[:id],
                                  display_id: field[:display_id]
                                })
  end

  def find_field(field_h, api_name)
    field_h.detect { |f| f[:api_name] == api_name }
  end

  def field_object(field)
    convert_to_ticket_obj(field)
  end

  def picklist_object(field)
    convert_to_picklist_object(field)
  end

  def task_field_object(field)
    convert_to_taskfield_obj(field)
  end

  def field_objs(fields_hash)
    fields_hash.map { |field| convert_to_ticket_obj(field) }
  end

  def choice_objs(fields_hash)
    fields_hash.map { |field| convert_to_choice_obj(field) }
  end
end
