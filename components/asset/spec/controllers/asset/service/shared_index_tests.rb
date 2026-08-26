require_relative("../../../spec_helper")


shared_examples 'shared_index_tests' do
  it("index with invalid pagination params") do
    get(:index, controller_params(:per_page => "invalid", :page => "invalid"))
    match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
    assert_response(400)
  end

  it("index with invalid fields") do
    get(:index, controller_params(:invalid_field => "dummy"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_field", :invalid_field)])
  end

  it("index without privilege") do
    begin
      allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
      # Expect either privilege to be checked (system may check either one first)
      expect_any_instance_of(User).to receive(:privilege?).with(anything, nil, options: { workspace_id: nil, account_level_access: false }).at_least(:once)
      get(:index, controller_params)
      assert_response(403)
    end
  end
end
