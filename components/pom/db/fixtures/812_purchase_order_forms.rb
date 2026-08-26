account = Account.current

unless account.purchase_order_form
  field_params = [{label: 'Order name', name: 'name'.freeze, placeholder: 'Enter order name', type: 1001, default: true, required: true, custom: false, deleted: false, editable: true, field_options: {pdf: false}, column_type_blob: true},
                  {label: 'Order number', name: 'po_number'.freeze, placeholder: 'Enter order number', type: 1001, default: true, required: true, custom: false, deleted: false, editable: true, field_options: {pdf: true}, column_type_blob: true},
                  {label: 'Vendor', name: 'vendor'.freeze, placeholder: 'Select vendor to display details', type: 1003, default: true, required: true, custom: false, deleted: false, editable: true, field_options: {pdf: true}},
                  {label: 'Currency', name: 'currency'.freeze, placeholder: 'Select currency', type: 1003, default: true, required: true, custom: false, deleted: false, editable: true, field_options: {pdf: false}},
                  {label: 'Department', name: 'department'.freeze, placeholder: 'Select department', type: 1003, default: true, required: false, custom: false, deleted: false, editable: true, field_options: {pdf: false}},
                  {label: 'Expected delivery date', name: 'expected_delivery_date'.freeze, type: 1018, default: true, required: false, custom: false, deleted: false, editable: true, field_options: {pdf: true}},
                  {label: 'Shipping Billing address', name: 'shipping_billing_address'.freeze, placeholder: 'Enter location details', type: 1001, default: true, required: true, custom: false, deleted: false, editable: true, field_options: {pdf: true}, column_type_blob: true},
                  {label: 'Terms And Conditions', name: 'cf_terms_and_conditions'.freeze, type: 1008, default: false, custom: true, deleted: false, editable: true, field_options: {pdf: true}, column_type_blob: true},
                  {label: 'Select a country', name: 'currency_country'.freeze, placeholder: 'Select a country', type: 1003, default: true, required: false, custom: false, deleted: false, editable: true, field_options: {pdf: false}, visible: false},]

  field_params.insert(2, {
    name: 'workspace_id',
    label: 'Workspace',
    type: 1003,
    placeholder: 'Select Workspace',
    default: true,
    required: true,
    custom: false,
    deleted: false,
    editable: true,
    field_options: {pdf: false}
    })

  field_params.each do |field_param|
    field_param.merge!({id: SecureRandom.hex(18)})
  end

  begin
    po_form = account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: account.cloned_account? ? [] : field_params)
    po_form.save!
  rescue => e
    form_errors = po_form ? po_form.errors.messages : nil
    NewRelic::Agent.notice_error(e, custom_params: {description: "Error occurred while creating Purchase Order form for ACC ID = #{account.id}", form_errors: form_errors.to_s})
  end
end