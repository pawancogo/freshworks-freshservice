# frozen_string_literal: true

require 'integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')
require Rails.root.join('spec/support/attachment_helper.rb')

# Integration test for ITIL Task Form Attachment Field API
# Tests attachment field CRUD operations for task forms
# Each test uses a specific module (ticket, change, problem, release) since code logic is shared

RSpec.describe 'ITIL Task Form Attachment Fields API', type: :request do
  include ::Itil::ItTaskFieldHelper
  include ::AttachmentHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current
  end

  # Helper to construct params following existing pattern
  def construct_update_params(mod, fields)
    { "#{mod}_task_field" => fields.to_json }
  end

  def setup_request_headers
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
  end

  def parsed_file_types(field)
    raw = field.dig(:field_options, :allowed_file_types)
    return [] if raw.blank?

    raw.is_a?(String) ? JSON.parse(raw) : raw
  end

  def ensure_attachment_field_exists(mod)
    make_account_current
    Account.current.clear_task_fields_from_cache(mod)
    all_fields = task_fields_json(mod)
    return if all_fields.any? { |f| f[:type] == task_attachment_type && f[:id].present? }

    all_fields << build_attachment_field_opts(label: "Setup_#{SecureRandom.hex(4)}", max_attachment_limit: 3)
    put task_field_update_path(mod), params: construct_update_params(mod, all_fields), headers: headers, as: :json
    make_account_current
    Account.current.clear_task_fields_from_cache(mod)
  end

  context 'Feature flag validation' do
    before do
      make_account_current
      setup_request_headers
    end

    # Covers: Feature flag disabled scenario - only ERM flag check is required
    # Using ticket module
    it 'should fail to create attachment field when itsm_task_new_field_types flag is disabled', testID: [] do
      mod = :ticket
      reset_task_form(mod)
      field_path = task_field_update_path(mod)
      clear_flag(:itsm_task_new_field_types)

      all_fields = task_fields_json(mod).select { |f| f[:default] }
      all_fields << build_attachment_field_opts(max_attachment_limit: 3)

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body).with_indifferent_access
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('field type is invalid')
    end
  end

  context 'when attachment field feature is enabled' do
    before do
      make_account_current
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_task_new_field_types)
      setup_request_headers
    end

    after do
      make_account_current
      clear_flag(:itsm_task_new_field_types)
      disable_feature(:formula_attachment_fields)
    end

    # ==========================================
    # CREATE ATTACHMENT FIELD TESTS
    # ==========================================

    it 'should successfully create attachment field with custom label and verify max_attachment_limit settings',
       testID: %w[61801845 61801846 61801858 61801860 61801716 61801717 61801729 61801759 61801760 61801772 61801802 61801803 61801815 61801731 61801774 61801817] do
      mod = :ticket
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      custom_label = "My Custom Attachment_#{SecureRandom.hex(4)}"
      at_field = build_attachment_field_opts(label: custom_label, max_attachment_limit: 1)
      all_fields << at_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      created_field = json[root_key].find { |f| f[:label] == custom_label }
      expect(created_field).to be_present
      expect(created_field[:label]).to eq(custom_label)
      expect(created_field[:column_name]).to start_with('gf_attachment_')
      expect(created_field[:field_options][:max_attachment_limit]).to eq(1)
    end

    it 'should fail to create attachment field with empty label',
       testID: %w[61801718 61801761 61801804 61801847] do
      mod = :problem
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      all_fields << build_attachment_field_opts(label: '', max_attachment_limit: 3)

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
    end

    it 'should create attachment fields with different mandatory settings',
       testID: %w[61801719 61801720 61801721 61801722 61801762 61801763 61801764 61801765 61801805 61801806 61801807 61801808 61801848 61801849 61801850 61801851] do
      mod = :change
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)

      # Create 4 fields with different mandatory combinations
      field1 = build_attachment_field_opts(label: "Required_Create_#{SecureRandom.hex(4)}", required_for_create: true, required_for_closure: false)
      field2 = build_attachment_field_opts(label: "Required_Closure_#{SecureRandom.hex(4)}", required_for_create: false, required_for_closure: true)
      field3 = build_attachment_field_opts(label: "Required_Both_#{SecureRandom.hex(4)}", required_for_create: true, required_for_closure: true)
      field4 = build_attachment_field_opts(label: "Required_None_#{SecureRandom.hex(4)}", required_for_create: false, required_for_closure: false)

      all_fields << field1 << field2 << field3 << field4

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access

      created_field1 = json[root_key].find { |f| f['label'] == field1[:label] }
      expect(created_field1).to be_present
      expect(created_field1[:field_options][:required_for_create]).to eq('true')
      expect(created_field1[:field_options][:required_for_closure]).to eq('false')

      created_field2 = json[root_key].find { |f| f['label'] == field2[:label] }
      expect(created_field2).to be_present
      expect(created_field2[:field_options][:required_for_create]).to eq('false')
      expect(created_field2[:field_options][:required_for_closure]).to eq('true')

      created_field3 = json[root_key].find { |f| f[:label] == field3[:label] }
      expect(created_field3).to be_present
      expect(created_field3[:field_options][:required_for_create]).to eq('true')
      expect(created_field3[:field_options][:required_for_closure]).to eq('true')

      created_field4 = json[root_key].find { |f| f[:label] == field4[:label] }
      expect(created_field4).to be_present
      expect(created_field4[:field_options][:required_for_create]).to eq('false')
      expect(created_field4[:field_options][:required_for_closure]).to eq('false')
    end

    it 'should create attachment fields with different file type configurations',
       testID: %w[61801723 61801724 61801727 61801728 61801766 61801767 61801770 61801771 61801809 61801810 61801813 61801814 61801852 61801853 61801856 61801857 61815913 61815915] do
      mod = :problem
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)

      # Create 2 fields: one with empty types (all allowed), one with specific types
      field1 = build_attachment_field_opts(label: "All_Types_#{SecureRandom.hex(4)}", max_attachment_limit: 3)
      field1[:field_options][:allowed_file_types] = [].to_json

      field2 = build_attachment_field_opts(label: "Specific_Types_#{SecureRandom.hex(4)}", max_attachment_limit: 3)
      field2[:field_options][:allowed_file_types] = %w[.pdf .doc .xls .jpg .png].to_json

      all_fields << field1 << field2

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access

      created_field1 = json[root_key].find { |f| f[:label] == field1[:label] }
      expect(created_field1).to be_present
      expect(parsed_file_types(created_field1)).to eq([])

      created_field2 = json[root_key].find { |f| f[:label] == field2[:label] }
      expect(created_field2).to be_present
      expect(parsed_file_types(created_field2)).to match_array(%w[.pdf .doc .xls .jpg .png])
    end

    it 'should fail to create attachment field with max_attachment_limit greater than 10',
       testID: %w[61801730 61801773 61801816 61801859] do
      mod = :problem
      reset_task_form(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      at_field = build_attachment_field_opts(max_attachment_limit: 11)
      all_fields << at_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body).with_indifferent_access
      # Error is added to form model and rendered via render_service_errors
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Number of files allowed must be between 1 and 10')
    end

    it 'should create attachment fields with different max_attachment_limit values',
       testID: %w[61801729 61801732 61801772 61801775 61801815 61801818 61801858 61801861] do
      mod = :release
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)

      # Create 2 fields: one with custom limit (7), one with maximum limit (10)
      field1 = build_attachment_field_opts(label: "Custom_Limit_#{SecureRandom.hex(4)}", max_attachment_limit: 7)
      field2 = build_attachment_field_opts(label: "Max_Limit_#{SecureRandom.hex(4)}", max_attachment_limit: 10)

      all_fields << field1 << field2

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access

      created_field1 = json[root_key].find { |f| f[:label] == field1[:label] }
      expect(created_field1).to be_present
      expect(created_field1[:field_options][:max_attachment_limit]).to eq(7)

      created_field2 = json[root_key].find { |f| f[:label] == field2[:label] }
      expect(created_field2).to be_present
      expect(created_field2[:field_options][:max_attachment_limit]).to eq(10)
    end

    # Using problem module
    it 'should fail to create attachment field with max_attachment_limit of 0', testID: [] do
      mod = :problem
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      at_field = build_attachment_field_opts(max_attachment_limit: 0)
      all_fields << at_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body).with_indifferent_access
      # Error is added to form model and rendered via render_service_errors
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Number of files allowed must be between 1 and 10')
    end

    it 'should successfully create attachment fields up to max limit',
       testID: %w[61801733 61801734 61801776 61801777 61801819 61801820 61801862 61801863] do
      mod = :ticket
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      # Count existing attachment fields
      existing_attachment_fields = all_fields.select { |f| f[:type] == task_attachment_type }
      existing_count = existing_attachment_fields.count
      # Only create remaining fields to reach the limit (don't exceed)
      remaining_count = task_attachment_field_limit - existing_count
      # Skip if already at limit
      if remaining_count > 0
        remaining_count.times { |i| all_fields << build_attachment_field_opts(label: "Attachment_#{existing_count + i + 1}", max_attachment_limit: 3) }

        put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body).with_indifferent_access
        attachment_fields = json[root_key].select { |f| f[:type] == task_attachment_type }
        expect(attachment_fields.count).to eq(task_attachment_field_limit)
      else
        # Already at limit, just verify
        get field_path, headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body).with_indifferent_access
        attachment_fields = json[root_key].select { |f| f[:type] == task_attachment_type }
        expect(attachment_fields.count).to eq(task_attachment_field_limit)
      end
    end

    it 'should fail to create attachment fields when exceeding limit',
       testID: %w[61801747 61801790 61801833 61801876] do
      mod = :change
      reset_task_form(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      # Count existing attachment fields
      existing_attachment_fields = all_fields.select { |f| f[:type] == task_attachment_type }
      existing_count = existing_attachment_fields.count
      # Create one more than the limit allows
      fields_to_create = (task_attachment_field_limit - existing_count) + 1
      fields_to_create.times { |i| all_fields << build_attachment_field_opts(label: "Attachment_#{existing_count + i + 1}", max_attachment_limit: 3) }

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body).with_indifferent_access
      # Error is added to form model and rendered via render_service_errors
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('Max custom fields reached')
    end

    it 'should fail to create attachment field with invalid file types (not in account whitelist)',
       testID: %w[61815930 61815932] do
      # Set account whitelist
      whitelist_attachment_extension(%w[.pdf .doc .xls])
      mod = :problem
      reset_task_form(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      at_field = build_attachment_field_opts(max_attachment_limit: 3)
      at_field[:field_options][:allowed_file_types] = %w[.pdf .exe .jpg].to_json # .exe and .jpg not in whitelist
      all_fields << at_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body).with_indifferent_access
      error_msg = json[:message][:error_msg] || json[:error_msg]
      expect(error_msg.join).to include('has invalid file types. Fix it and try saving.')
    end

    it 'should create attachment field with file types that are subset of account whitelist',
       testID: %w[61815923 61815925 61815927] do
      # Set account whitelist
      whitelist_attachment_extension(%w[.pdf .doc .xls .jpg .png])
      mod = :problem
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      at_field = build_attachment_field_opts(max_attachment_limit: 3)
      field_label = at_field[:label]
      at_field[:field_options][:allowed_file_types] = %w[.pdf .doc].to_json # Subset of whitelist
      all_fields << at_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      created_field = json[root_key].find { |f| f[:label] == field_label }
      expect(created_field).to be_present
      expect(parsed_file_types(created_field)).to match_array(%w[.pdf .doc])
    end

    it 'should correctly calculate attachment field limit in field_limit_by_type', testID: [] do
      mod = :release
      reset_task_form(mod)
      field_path = task_field_update_path(mod)
      # Get existing fields to count attachment fields
      all_fields = task_fields_json(mod)
      existing_attachment_fields = all_fields.select { |f| f[:type] == task_attachment_type }
      existing_count = existing_attachment_fields.count

      # Get fields and verify field_limit_by_type
      get field_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      field_limit_by_type = json[:meta][:field_limit_by_type]
      attachment_type_key = 'custom_attachment'
      # Should show remaining (10 limit - existing count)
      expect(field_limit_by_type[attachment_type_key]).to eq(task_attachment_field_limit - existing_count)
    end

    # ==========================================
    # UPDATE ATTACHMENT FIELD TESTS
    # ==========================================

    it 'should update attachment field label',
       testID: %w[61801735 61801778 61801821 61801864] do
      mod = :ticket
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      ensure_attachment_field_exists(mod)

      all_fields = task_fields_json(mod)
      field_index = all_fields.find_index { |f| f[:type] == task_attachment_type && f[:id].present? }

      field_to_update = all_fields[field_index].with_indifferent_access
      field_id = field_to_update[:id]
      updated_label = "Updated_#{SecureRandom.hex(4)}"
      field_to_update[:label] = updated_label
      field_to_update[:action] = 'update'
      # Update the element in the array so changes are included in payload
      all_fields[field_index] = field_to_update

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      updated_field = json[root_key].find { |f| f[:id] == field_id }
      expect(updated_field).to be_present
      expect(updated_field[:label]).to eq(updated_label)
      expect(updated_field[:type]).to eq(task_attachment_type)
    end

    it 'should update attachment field mandatory settings',
       testID: %w[61801737 61801780 61801823 61801866] do
      mod = :ticket
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      ensure_attachment_field_exists(mod)

      all_fields = task_fields_json(mod)
      field_index = all_fields.find_index { |f| f[:type] == task_attachment_type && f[:id].present? }

      field_to_update = all_fields[field_index].with_indifferent_access
      field_id = field_to_update[:id]
      field_to_update[:field_options] ||= {}
      field_to_update[:field_options][:required_for_create] = true
      field_to_update[:field_options][:required_for_closure] = true
      field_to_update[:action] = 'update'
      # Update the element in the array so changes are included in payload
      all_fields[field_index] = field_to_update

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      updated_field = json[root_key].find { |f| f[:id] == field_id }
      expect(updated_field).to be_present
      expect(updated_field[:field_options][:required_for_create]).to eq('true')
      expect(updated_field[:field_options][:required_for_closure]).to eq('true')
    end

    it 'should update attachment field allowed_file_types',
       testID: %w[61801738 61801781 61801824 61801867] do
      mod = :ticket
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      ensure_attachment_field_exists(mod)

      all_fields = task_fields_json(mod)
      field_index = all_fields.find_index { |f| f[:type] == task_attachment_type && f[:id].present? }

      field_to_update = all_fields[field_index].with_indifferent_access
      field_id = field_to_update[:id]
      field_to_update[:field_options] ||= {}
      field_to_update[:field_options][:allowed_file_types] = %w[.pdf .doc .xls .jpg .png].to_json
      field_to_update[:action] = 'update'
      # Update the element in the array so changes are included in payload
      all_fields[field_index] = field_to_update

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      updated_field = json[root_key].find { |f| f[:id] == field_id }
      expect(updated_field).to be_present
      expect(parsed_file_types(updated_field)).to match_array(%w[.pdf .doc .xls .jpg .png])
    end

    it 'should update attachment field max_attachment_limit',
       testID: %w[61801739 61801782 61801825 61801868] do
      mod = :ticket
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      ensure_attachment_field_exists(mod)

      all_fields = task_fields_json(mod)
      field_index = all_fields.find_index { |f| f[:type] == task_attachment_type && f[:id].present? }

      field_to_update = all_fields[field_index].with_indifferent_access
      field_id = field_to_update[:id]
      field_to_update[:field_options] ||= {}
      field_to_update[:field_options][:max_attachment_limit] = 8
      field_to_update[:action] = 'update'
      all_fields[field_index] = field_to_update

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      updated_field = json[root_key].find { |f| f[:id] == field_id }
      expect(updated_field).to be_present
      expect(updated_field[:field_options][:max_attachment_limit]).to eq(8)
    end

    # ==========================================
    # DELETE ATTACHMENT FIELD TESTS
    # ==========================================

    it 'should delete attachment field',
       testID: %w[61801736 61801779 61801822 61801865] do
      mod = :change
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)

      # First create an attachment field to delete
      all_fields = task_fields_json(mod)
      attachment_field = build_attachment_field_opts(label: 'To Delete Field')
      all_fields << attachment_field

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      make_account_current
      # Now get the created field to delete it
      all_fields = task_fields_json(mod)
      field_index = all_fields.find_index { |f| f[:type] == task_attachment_type && f[:id].present? }

      field_to_delete = all_fields[field_index].with_indifferent_access
      field_id = field_to_delete[:id]
      field_to_delete[:deleted] = true
      field_to_delete[:action] = 'delete'
      # Update the element in the array so changes are included in payload
      all_fields[field_index] = field_to_delete

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access
      deleted_field = json[root_key].find { |f| f[:id] == field_id }
      expect(deleted_field).to be_nil
    end

    # ==========================================
    # FILE TYPE SANITIZATION AND COLUMN NAME TESTS
    # ==========================================

    # Using release module - combines sanitization and column name tests
    it 'should sanitize allowed file types and assign sequential column names',
       testID: %w[61801726 61801728 61801769 61801771 61801812 61801814 61801855] do
      mod = :release
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      all_fields = task_fields_json(mod)
      # Count existing attachment fields to determine starting index
      existing_attachment_fields = all_fields.select { |f| f[:type] == task_attachment_type }
      existing_count = existing_attachment_fields.count

      # Create 2 fields: one for sanitization test, one for column name verification
      at_field1 = build_attachment_field_opts(label: "Sanitize_#{SecureRandom.hex(4)}", max_attachment_limit: 3)
      at_field1[:field_options][:allowed_file_types] = [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg', nil, ' ', '.pdf'].to_json

      at_field2 = build_attachment_field_opts(label: "Column_#{SecureRandom.hex(4)}", max_attachment_limit: 3)

      all_fields << at_field1 << at_field2

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access

      # Verify sanitization
      created_field1 = json[root_key].find { |f| f[:label] == at_field1[:label] }
      expect(created_field1).to be_present
      expect(parsed_file_types(created_field1)).to match_array(%w[.pdf .doc .xls .jpg])

      # Verify column names are sequential
      attachment_fields = json[root_key]
        .select { |f| f[:type] == task_attachment_type }
        .sort_by { |f| f[:column_name] }

      new_fields = attachment_fields.last(2)
      idx = 0
      while idx < new_fields.length
        field = new_fields[idx]
        expected_column = format('gf_attachment_%02d', existing_count + idx + 1)
        expect(field[:column_name]).to eq(expected_column)
        idx += 1
      end
    end

    # ==========================================
    # EDGE CASE TESTS
    # ==========================================

    # Using release module - combines edge case tests
    it 'should handle edge cases: special characters, and non-English characters', testID: [] do
      mod = :release
      reset_task_form(mod)
      root_key = task_field_root_key(mod)
      field_path = task_field_update_path(mod)
      # Test special characters and non-English characters in one request
      all_fields = task_fields_json(mod)
      special_label = "#{Faker::Lorem.characters(number: 10)}Field!@#\$%^&*()_+-=[]{}|;:,./<>?"
      all_fields << build_attachment_field_opts(label: special_label, max_attachment_limit: 3)
      all_fields << build_attachment_field_opts(label: 'लेबल हिंदी', max_attachment_limit: 3)
      all_fields << build_attachment_field_opts(label: '标签中文', max_attachment_limit: 3)
      all_fields << build_attachment_field_opts(label: 'العربية تسمية', max_attachment_limit: 3)

      put field_path, params: construct_update_params(mod, all_fields), headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body).with_indifferent_access

      # Verify special characters
      created_field = json[root_key].find { |f| CGI.unescapeHTML(f[:label]) == special_label }
      expect(created_field).to be_present
      expect(CGI.unescapeHTML(created_field[:label])).to eq(special_label)

      # Verify non-English characters
      attachment_fields = json[root_key].select { |f| f[:type] == task_attachment_type }
      expect(attachment_fields.map { |f| f[:label] }).to include('लेबल हिंदी', '标签中文', 'العربية تسمية')
    end
  end
end
