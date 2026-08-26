# frozen_string_literal: true
def mock_department_field_hypertail_response_create
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721894809424, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_untitled', parent_id: nil, column_name: 'cf_str07', field_type: 'custom_dropdown', id: 'dc1e8e34-5579-4dc2-a0f1-276e3db63b4e', field_options: { im_api_name: 'Default Department Form::cf_untitled' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-25 08:06:49', required: true, updated_at: '2024-07-25 08:06:49', form_id: 12, deleted: false }, type: 'departmentformfield' }, action: 'create'
    }
  }
end

def mock_department_field_hypertail_response_create_custom_field_not_required
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721894809424, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_untitled', parent_id: nil, column_name: 'cf_str07', field_type: 'custom_dropdown', id: 'dc1e8e34-5579-4dc2-a0f1-276e3db63b4e', field_options: { im_api_name: 'Default Department Form::cf_untitled' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-25 08:06:49', required: false, updated_at: '2024-07-25 08:06:49', form_id: 12, deleted: false }, type: 'departmentformfield' }, action: 'create'
    }
  }
end

def mock_department_field_hypertail_response_create_required_val_nil
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721894809424, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_untitled', parent_id: nil, column_name: 'cf_str07', field_type: 'custom_dropdown', id: 'dc1e8e34-5579-4dc2-a0f1-276e3db63b4e', field_options: { im_api_name: 'Default Department Form::cf_untitled' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-25 08:06:49', required: nil, updated_at: '2024-07-25 08:06:49', form_id: 12, deleted: false }, type: 'departmentformfield' }, action: 'create'
    }
  }
end

def mock_department_field_hypertail_response_update
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1721989318341, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: { label: ['test single line 31', 'test single line 32'], ignore_label: ['<p><br></p>', '<p><br></p>'], custom_fields: {}, string_uc_test: ['test 1', 'test 2'], text_uc_test: ['test 1', 'test 2'] }, properties: { actor: { name: 'Nikhil' }, name: 'cf_test_single_line_31', parent_id: nil, column_name: 'cf_str06', field_type: 'custom_text', label: 'test single line 32', id: '0d696e45-8d5f-4df2-a36f-151e8d3c85d5', field_options: { im_api_name: 'Default Department Form::cf_test_single_line_31' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-24 09:45:28', required: true, updated_at: '2024-07-26 10:21:57', form_id: 12, deleted: false }, type: 'departmentformfield' }, action: 'update'
    }
  }
end

def mock_department_field_hypertail_response_destroy
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1722324817184, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_test_single_line_31', parent_id: nil, column_name: 'cf_str06', field_type: 'custom_text', label: 'test single line 32', id: '0d696e45-8d5f-4df2-a36f-151e8d3c85d5', field_options: { im_api_name: 'Default Department Form::cf_test_single_line_31' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-24 09:45:28', required: true, updated_at: '2024-07-30 07:33:36', form_id: 12, deleted: true }, type: 'departmentformfield' }, action: 'destroy'
    }
  }
end

def mock_department_field_hypertail_response_delete
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1722324817184, object: { type: 'departmentformfield' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, name: 'cf_test_single_line_31', parent_id: nil, column_name: 'cf_str06', field_type: 'custom_text', label: 'test single line 32', id: '0d696e45-8d5f-4df2-a36f-151e8d3c85d5', field_options: { im_api_name: 'Default Department Form::cf_test_single_line_31' }, ip_address: '127.0.0.1', default: false, created_at: '2024-07-24 09:45:28', required: true, updated_at: '2024-07-30 07:33:36', form_id: 12, deleted: true }, type: 'departmentformfield' }, action: 'delete'
    }
  }
end
