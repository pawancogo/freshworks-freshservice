# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments

require 'spec_helper'

RSpec.describe ApiRolesController, type: :controller, v2_controller: true do
  include RolesTestHelper
  include ControllerTestHelper
  include WorkspacesHelper
  before { setup }

  def common_setup
    BaseRedis.set_key(@account.copilot_license_key, 0)
  end

  def wrap_cname(params)
    { api_role: params }
  end

  it 'test_index_private_api' do
    stub_private_api
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'test_handle_show_request_for_missing_role' do
    get :show, construct_params(id: 2000)
    expect(response).to have_http_status(404)
    expect(response.body).to eql('')
  end

  it 'test_handle_show_request_for_invalid_role_id' do
    get :show, construct_params(id: Faker::Name.name)
    expect(response).to have_http_status(404)
    expect(response.body).to eql('')
  end

  it 'test_create_role_with_invalid_role_type' do
    stub_private_api

    params = { name: Faker::Lorem.word, privileges: [:view_ci], role_type: 990 }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'test_create_role_without_role_type' do
    stub_private_api

    params = { name: Faker::Lorem.word, privileges: [:view_ci] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'test_create_admin_role_with_invalid_fields' do
    stub_private_api
    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES + Helpdesk::Roles::ESM_DATA_ACCESS_PRIVILEGES, role_type: Role::ROLE_TYPES[:admin], descrition: 'test' }
    post :create, params: construct_params({}, params)[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    match_json([bad_request_error_pattern('descrition', :invalid_field)])
  ensure
    stub_public_api
  end

  it 'test_create_admin_role' do
    stub_private_api

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES + Helpdesk::Roles::ESM_DATA_ACCESS_PRIVILEGES, role_type: Role::ROLE_TYPES[:admin] }
    post :create, construct_params({}, params)
    role = @account.roles.find_by(name: role_name)
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    expected_privileges = Helpdesk::Roles::ESM_ADMIN_PRIVILEGES.dup << 'view_itil_advanced_reports'
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: expected_privileges, role_type: Role::ROLE_TYPES[:admin] }, role))
  ensure
    stub_public_api
  end

  it 'test_create_admin_role_with_manage_team_dashboard_privilege' do
    set_private_api

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: %w(view_admin manage_team_dashboards), role_type: Role::ROLE_TYPES[:admin] }
    post :create, params: controller_params({api_role: params}, false)[:params]
    role = @account.roles.find_by(name: role_name)
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    expected_privileges = %w(view_admin manage_team_dashboards)
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: expected_privileges, role_type: Role::ROLE_TYPES[:admin] }, role))
  ensure
    set_public_api
  end

  it 'renders errors when role creation fails' do
    set_private_api
    params = { name: 'Freddy Insights', privileges: %w(view_admin), role_type: Role::ROLE_TYPES[:admin] }
    post :create, params: controller_params({api_role: params}, false)[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('base', I18n.t('validation.restricted_name'))])
  ensure
    set_public_api
  end

  it 'test_create_data_role_without_analytics_privileges' do
    stub_private_api

    role_name = Faker::Lorem.characters(number: 10)
    privileges = %w[delete_topic edit_topic delete_solution view_solutions publish_solution manage_tickets forward_ticket]
    # view_manage_knowledge_cues is automatically added when publish_solution is present (clubbed privilege)
    expected_privileges = privileges + ['view_manage_knowledge_cues']
    params = { name: role_name, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES + privileges, role_type: Role::ROLE_TYPES[:data] }
    post :create, construct_params({}, params)
    role = @account.roles.find_by(name: role_name)
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: expected_privileges, role_type: Role::ROLE_TYPES[:data] }, role))
  ensure
    stub_public_api
  end

  it 'test_create_role_with_existing_name' do
    stub_private_api

    custom_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: ['mange_tickets'])
    post :create, construct_params({}, { name: custom_role.name, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES, role_type: Role::ROLE_TYPES[:data] })
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('name', I18n.t('flash.roles.name_exists'))])
  ensure
    stub_public_api
  end

  it 'test_create_role_with_existing_name_capitalized' do
    stub_private_api

    custom_role = create_role_without_ticket_tasks
    post :create, construct_params({}, { name: custom_role.name.upcase, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES, role_type: Role::ROLE_TYPES[:data] })
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('name', 'Name has already been taken', code: :invalid_value)])
  ensure
    stub_public_api
  end

  it 'test_create_data_role_with_analytics_privileges' do
    stub_private_api

    role_name = Faker::Lorem.characters(number: 10)
    privileges = %w[view_changes create_changes view_releases delete_releases analytics_view_assets analytics_edit_assets]
    params = { name: role_name, privileges: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES + privileges, role_type: Role::ROLE_TYPES[:data] }
    post :create, construct_params({}, params)
    role = @account.roles.find_by(name: role_name)
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    privileges << 'view_itil_advanced_reports'
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: privileges, role_type: Role::ROLE_TYPES[:data] }, role))
  ensure
    stub_public_api
  end

  it 'test_create_role_without_privilege_list' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, role_type: Role::ROLE_TYPES[:admin] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('errors.messages.datatype_mismatch'), expected_data_type: 'Array', code: 'missing_field')])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_create_role_with_empty_privileges_array' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: [], role_type: Role::ROLE_TYPES[:admin] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_create_role_with_blank_privileges' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: ['', ' ', nil], role_type: Role::ROLE_TYPES[:data] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_create_role_with_invalid_privilege_names' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: %w[rfrfrf invalid_priv], role_type: Role::ROLE_TYPES[:admin] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_all_invalid'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_create_role_with_invalid_privilege_list_type' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    role_name = Faker::Lorem.characters(number: 10)
    params = { name: role_name, privileges: 'invalid_string', role_type: Role::ROLE_TYPES[:admin] }
    post :create, construct_params({}, params)
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([{
      field: 'privilege_list',
      message: 'The value provided is of type String.It should be of type Array',
      code: 'datatype_mismatch'
    }])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_default_role' do
    stub_private_api
    test_role = @account.roles.account_admin_role
    put :update, construct_params({ id: test_role.id }, { name: 'new_name' })
    expect(response).to have_http_status(403)
  ensure
    stub_public_api
  end

  it 'test_update_role_type' do
    stub_private_api

    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: ['mange_tickets'])
    put :update, construct_params({ id: test_role.id }, { role_type: Role::ROLE_TYPES[:data] })
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'test_update_admin_role' do
    stub_private_api

    privileges = %w[view_admin manage_department view_department manage_account]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    privileges << 'manage_configuration_settings'
    put :update, construct_params({ id: test_role.id }, { privileges: privileges })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'should not remove user field privilege while update custom admin_role' do
    stub_private_api
    privileges = %w[view_admin manage_department view_department manage_account view_field_groups edit_field_groups]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    privileges << 'manage_configuration_settings'
    put :update, params: { id: test_role.id, privileges: privileges }, format: :json
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(test_role.reload.abilities.include?(:view_field_groups)).to be(true)
    expect(test_role.reload.abilities.include?(:edit_field_groups)).to be(true)
  ensure
    stub_public_api
  end

  it 'test_update_data_role' do
    stub_private_api

    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    privileges << 'manage_releases'
    put :update, construct_params({ id: test_role.id }, { privileges: privileges })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'test_update_role_should_render_failure' do
    stub_private_api

    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    privileges << 'manage_releases'
    allow_any_instance_of(Role).to receive(:update).and_return(false)
    allow_any_instance_of(Role).to receive(:errors).and_return({ 'key': 'invalid_value' })
    allow_any_instance_of(Role).to receive_message_chain(:errors, :full_messages, :to_sentence).and_return('invalid_value')
    put :update, construct_params({ id: test_role.id }, { privileges: privileges })
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'test_update_role_with_empty_privileges_array' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: [])
    put :update, construct_params({ id: test_role.id }, { privileges: [] })
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_with_blank_privileges' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    privileges = %w[view_ci view_releases edit_problems]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    put :update, construct_params({ id: test_role.id }, { privileges: ['', ' ', nil] })
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_name_when_existing_role_has_empty_privileges' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: ['view_admin'])
    test_role.update_column(:privileges, 0)
    test_role.reload
    put :update, construct_params({ id: test_role.id }, { name: 'Updated Name' })
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_name_when_existing_role_has_valid_privileges' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: ['view_admin'])
    put :update, construct_params({ id: test_role.id }, { name: 'Updated Name' })
    expect(response).to have_http_status(200)
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_description_when_existing_role_has_empty_abilities' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: ['view_admin'])
    test_role.update_column(:privileges, 0)
    test_role.reload
    expect(test_role.abilities).to eq([])
    put :update, construct_params({ id: test_role.id }, { description: 'New Description' })
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_cannot_be_empty'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_when_existing_role_has_non_empty_abilities' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w[view_admin manage_agents])
    expect(test_role.abilities).not_to be_empty
    put :update, construct_params({ id: test_role.id }, { description: 'Updated description' })
    expect(response).to have_http_status(200)
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_when_item_abilities_is_nil' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: ['view_ci'])
    validation = RoleValidation.new({ description: 'test' }, test_role, { action: :update })
    allow(test_role).to receive(:abilities).and_return(nil)
    expect(validation.send(:existing_privileges_empty?)).to be_nil
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_when_item_is_nil' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    validation = RoleValidation.new({ description: 'test' }, nil, { action: :update })
    expect(validation.send(:existing_privileges_empty?)).to be_nil
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_role_with_invalid_privilege_names' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    privileges = %w[view_admin manage_department]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    put :update, construct_params({ id: test_role.id }, { privileges: %w[rfrfrf invalid_priv] })
    expect(response).to have_http_status(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege_list', I18n.t('validation.role_privileges_all_invalid'))])
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_update_existing_role_with_empty_privileges_by_providing_valid_privileges' do
    stub_private_api
    @account.enable_er_restrict_empty_role!

    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: ['view_admin'])
    test_role.update_column(:privileges, 0)
    test_role.reload
    put :update, construct_params({ id: test_role.id }, { privileges: ['view_admin'] })
    expect(response).to have_http_status(200)
  ensure
    @account.clear_er_restrict_empty_role!
    stub_public_api
  end

  it 'test_clone_admin_role' do
    stub_private_api

    privileges = %w[manage_department view_department manage_account]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    get :clone, construct_params({ id: test_role.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ id: nil, created_at: nil, updated_at: nil, name: "#{I18n.t('dispatch.copy_of')} #{test_role.name}", role_type: Role::ROLE_TYPES[:admin], privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'test_clone_default_role' do
    stub_private_api
    privileges = Itil::RolesConstants::FREDDY_AI_PRIVILEGES.map(&:to_s)
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Freddy Copilot', privilege_list: privileges)
    test_role.update_column(:default, true)
    get :clone, construct_params({ id: test_role.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['role']['privileges']).to match_array(privileges)
  ensure
    stub_public_api
  end

  it 'test_clone_data_role' do
    stub_private_api

    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    get :clone, construct_params({ id: test_role.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ id: nil, created_at: nil, updated_at: nil, role_type: Role::ROLE_TYPES[:data], name: "#{I18n.t('dispatch.copy_of')} #{test_role.name}", privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'test_show_admin_role' do
    stub_private_api

    privileges = %w[manage_department view_department manage_account]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    get :show, construct_params({ id: test_role.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ role_type: Role::ROLE_TYPES[:admin], privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'test_show_data_role' do
    stub_private_api

    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    get :show, construct_params({ id: test_role.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(role_pattern({ role_type: Role::ROLE_TYPES[:data], privileges: privileges }, test_role))
  ensure
    stub_public_api
  end

  it 'test_destroy_role_with_active_agents' do
    stub_private_api
    custom_role = create_role_without_ticket_tasks
    add_test_agent(@account, { role: custom_role.id })
    delete :destroy, construct_params(id: custom_role.id)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('destroy', I18n.t('flash.roles.delete.not_allowed'))])
  ensure
    stub_public_api
  end

  it 'test_destroy_role_without_agents' do
    stub_private_api

    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    delete :destroy, construct_params(id: test_role.id)
    expect(response).to have_http_status(204)
    expect(@account.roles.where(id: test_role.id).exists?).to be_falsey
  ensure
    stub_public_api
  end

  it 'test_destroy_role_with_inactive_agents' do
    stub_private_api
    custom_role = create_role_without_ticket_tasks
    user = add_test_agent(@account, {role: custom_role.id, deleted: true})
    delete :destroy, construct_params(id: custom_role.id)
    user.reload
    expect(response).to have_http_status(204)
    expect(@account.roles.where(id: custom_role.id).exists?).to be_falsey
  ensure
    stub_public_api
  end

  it 'renders errors when role deletion fails' do
    set_private_api
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w(view_admin))
    allow_any_instance_of(Role).to receive(:destroy).and_return(false)
    allow_any_instance_of(Role).to receive(:errors).and_return({ 'base': 'deletion error' })
    allow_any_instance_of(Role).to receive_message_chain(:errors, :full_messages, :to_sentence).and_return('deletion error')
    delete :destroy, construct_params(id: test_role.id)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    set_public_api
  end

  it 'test_agents_with_deleted_agents' do
    stub_private_api
    custom_role = create_role_without_ticket_tasks
    add_test_agent(@account, {role: custom_role.id, deleted: true})
    get :agents, construct_params(id: custom_role.id)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['users'].count).to be(0)
  ensure
    stub_public_api
  end

  it 'should not show agents which belongs to deleted workspaces' do
    stub_private_api
    Role.seed_workspace_admin_role
    role = Role.find_by(name: 'Workspace Admin')
    workspace = create_workspace(name: Faker::Lorem.word)
    user = add_test_agent(@account, {role: role.id, deleted: false})
    user.user_roles[0].workspace_id = workspace.id
    user.save!
    workspace.state = Workspace::ARCHIVED_STATE
    workspace.save!
    get :agents, params: construct_params(id: role.id)[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['users'].count).to be(1)
  ensure
    stub_public_api
  end

  it 'test_agents_without_deleted_agents' do
    stub_private_api
    custom_role = create_role_without_ticket_tasks
    add_test_agent(@account, { role: custom_role.id })
    get :agents, construct_params(id: custom_role.id)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['users'].count).to be(1)
  ensure
    stub_public_api
  end

  it 'test_agents_includes_meta_when_er_granular_rbac_enabled' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:er_granular_rbac?).and_return(true)
    custom_role = create_role_without_ticket_tasks
    # Add multiple users - some deleted, some not
    add_test_agent(@account, { role: custom_role.id, deleted: false })
    add_test_agent(@account, { role: custom_role.id, deleted: false })
    add_test_agent(@account, { role: custom_role.id, deleted: true })
    total_count = custom_role.users.where(deleted: false).count

    get :agents, construct_params(id: custom_role.id, page: 1, per_page: 10)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['meta']).to be_present
    expect(parsed_response['meta']['total_count']).to eq(total_count)
  ensure
    stub_public_api
  end

  it 'test_agents_includes_meta_with_default_values_when_params_not_provided' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:er_granular_rbac?).and_return(true)
    custom_role = create_role_without_ticket_tasks
    add_test_agent(@account, { role: custom_role.id, deleted: false })
    total_count = custom_role.users.where(deleted: false).count

    get :agents, construct_params(id: custom_role.id)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['meta']).to be_present
    expect(parsed_response['meta']['total_count']).to eq(total_count)
  ensure
    stub_public_api
  end

  it 'should prevent role crud when redis is enabled' do
    stub_private_api

    allow(BaseRedis).to receive(:get_key).and_return(true)
    privileges = %w[view_admin manage_department view_department manage_account]
    test_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privileges)
    privileges << 'manage_configuration_settings'
    put :update, params: construct_params(id: test_role.id, privileges: privileges)[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should skip copilot license update if freddy is disabled' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    expect_any_instance_of(Role).to_not receive(:handle_copilot_license)
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should allow role update when copilot privilege is gettings added in already assigned role but license not breached' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    ag1 = add_agent(@account, {role_ids: [test_role.id]})
    ag2 = add_agent(@account, {role_ids: [test_role.id]})
    ag3 = add_agent(@account, {role_ids: [test_role.id]})
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
    allow_any_instance_of(Account).to receive(:co_pilot_lic_count).and_return(10)
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([ag1, ag2, ag3])
    privileges += %w[similar_incident_suggester freddy_co_pilot]
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should allow role update when copilot privilege is getting added in privlege list' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases freddy_co_pilot ticket_field_suggester]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return(test_role.users)
    allow_any_instance_of(Account).to receive(:subscribed_freddy_addon_licenses).and_return(100)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
    ag1 = add_agent(@account, {role_ids: [test_role.id]})
    ag2 = add_agent(@account, {role_ids: [test_role.id]})
    ag3 = add_agent(@account, {role_ids: [test_role.id]})
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([ag1, ag2, ag3])
    privileges += %w[similar_incident_suggester]
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should prevent role update when copilot privilege is gettings added in already created role and license is exhausted' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([1, 2, 3])
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    privileges += %w[freddy_co_pilot ticket_field_suggester similar_incident_suggester reply_suggester]
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors'][0]['message']).to eql(ErrorConstants::ERROR_MESSAGES[:copilot_license_limit_error])
  ensure
    stub_public_api
  end

  it 'should allow role update when there is no privilege change' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(3)
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([])
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases freddy_co_pilot reply_suggester]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
    add_test_esm_agent(@account, ws_info)
    add_test_esm_agent(@account, ws_info)
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should prevent role update when copilot privilege is not present, when privilge list contains other copilot privilege' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    privileges += %w[ticket_summary_generator]
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(test_role.non_copilot_users.length + 1)
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('privilege', :role_operation_not_supported)])
  ensure
    stub_public_api
  end

  it 'should allow role update when copilot privilege is getting removed in privlege list' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases freddy_co_pilot ticket_field_suggester similar_incident_suggester]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return(test_role.users)
    allow_any_instance_of(Account).to receive(:subscribed_freddy_addon_licenses).and_return(100)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
    ag1 = add_agent(@account, {role_ids: [test_role.id]})
    ag2 = add_agent(@account, {role_ids: [test_role.id]})
    ag3 = add_agent(@account, {role_ids: [test_role.id]})
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([ag1, ag2, ag3])
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should allow role update when there is no other copilot role users' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(3)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    add_agent(@account, {role_ids: [test_role.id]})
    privileges += %w[freddy_co_pilot reply_suggester]
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([])
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should not update redis when there is no user count change' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(3)
    privileges = %w[view_ci view_releases edit_problems view_itil_change_custom_reports manage_releases]
    test_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: privileges)
    ag1 = add_agent(@account, {role_ids: [test_role.id]})
    ag2 = add_agent(@account, {role_ids: [test_role.id]})
    ag3 = add_agent(@account, {role_ids: [test_role.id]})
    allow_any_instance_of(Role).to receive(:non_copilot_users).and_return([ag1, ag2, ag3])
    allow_any_instance_of(Account).to receive(:used_co_pilot_count).and_return(0)
    expect_any_instance_of(BaseRedis).to_not receive(:set_key)
    put :update, params: construct_params({ id: test_role.id }, { privileges: privileges })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should create role with freddy privileges' do
    stub_private_api

    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
    params = { name: Faker::Lorem.word, privileges: [:ticket_summary_generator, :freddy_co_pilot, :similar_incident_suggester, :reply_suggester], role_type: Role::ROLE_TYPES[:data] }
    post :create, params: construct_params({}, params)[:params]
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
  end

  it 'should create role with export tickets privilege' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)

    params = { name: Faker::Lorem.word, privileges: [:manage_tickets, :export_tickets], role_type: Role::ROLE_TYPES[:data] }
    post :create, params: controller_params({ api_role: params }, false)[:params]
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
  end

  it 'should create role with export assets privilege' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)

    params = { name: Faker::Lorem.word, privileges: [:export_ci], role_type: Role::ROLE_TYPES[:data] }
    post :create, params: controller_params({ api_role: params }, false)[:params]
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
  end

  it 'test_index_with_private_api' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow(Account.current).to receive(:used_co_pilot_count).and_return(5)
    allow(Account.current).to receive(:co_pilot_lic_count).and_return(10)

    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['meta']).to include(
      'used_co_pilot_count',
      'co_pilot_lic_count'
    )
  ensure
    stub_public_api
  end

  it 'test_index_with_er_granular_rbac' do
    stub_private_api
    allow_any_instance_of(Account).to receive(:er_granular_rbac?).and_return(true)
    allow(Role).to receive(:role_count_hash).and_return({})

    get :index, controller_params({ page: 1, per_page: 10, role_type: 'admin', q: 'test', order_by: 'name', order_type: 'asc' })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    expect(parsed_response['meta']).to include(
      'total_agent_roles',
      'total_admin_roles',
      'total_count',
      'page' => '1',
      'per_page' => '10',
      'order_by' => 'name',
      'order_type' => 'asc',
      'q' => 'test',
      'role_type' => 'admin'
    )
  ensure
    stub_public_api
  end

  describe '#load_objects' do
    before do
      stub_private_api
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when er_granular_rbac is enabled' do
      before do
        allow(@account).to receive(:er_granular_rbac?).and_return(true)
      end

      it 'loads roles with the specified role_type' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        data_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params({ role_type: 'admin' })

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include(admin_role.name)
        expect(parsed_response['roles'].map { |role| role['name'] }).not_to include(data_role.name)
      end

      it 'loads roles with the specified role_type' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        data_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params({ role_type: 'agent' })

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include(data_role.name)
        expect(parsed_response['roles'].map { |role| role['name'] }).not_to include(admin_role.name)
      end

      it 'filters roles by name when q is provided' do
        create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params({ q: 'Admin' })

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include('Admin Role')
        expect(parsed_response['roles'].map { |role| role['name'] }).not_to include('Data Role')
      end

      it 'orders roles by the specified order_by and order_type' do
        create_role(role_type: Role::ROLE_TYPES[:admin], name: 'B Role')
        create_role(role_type: Role::ROLE_TYPES[:admin], name: 'A Role')

        get :index, controller_params({ order_by: 'name', order_type: 'asc', q: 'Role', role_type: 'admin' })

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to eq(['A Role', 'B Role'])
      end

      it 'returns all roles when no filters are applied' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        data_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include(admin_role.name, data_role.name)
      end

      it 'returns all roles when no filters are applied' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        data_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include(admin_role.name, data_role.name)
      end
    end

    context 'when er_granular_rbac is disabled' do
      before do
        allow(@account).to receive(:er_granular_rbac?).and_return(false)
      end

      it 'loads all roles without applying filters' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: 'Admin Role')
        data_role = create_role(role_type: Role::ROLE_TYPES[:data], name: 'Data Role')

        get :index, controller_params

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['roles'].map { |role| role['name'] }).to include(admin_role.name, data_role.name)
      end
    end
  end

  describe 'multi_entity_ui flag and Account Admin entity privileges in JSON' do
    let(:account_admin_role) { @account.roles.find_by!(name: Itil::RolesConstants::ACCOUNT_ADMIN) }

    shared_examples 'account admin entity privileges in private API' do |expect_listed:|
      let(:entity_privs) { %w[view_entities manage_entities] }

      it 'matches expectations on index' do
        stub_private_api
        get :index, controller_params
        expect(response).to have_http_status(:ok)
        admin_payload = parsed_response['roles'].find { |r| r['id'] == account_admin_role.id }
        expect(admin_payload).to be_present
        privs = Array(admin_payload['privileges']).map(&:to_s)
        if expect_listed
          expect(privs).to include(*entity_privs)
        else
          expect(privs).not_to include(*entity_privs)
        end
      ensure
        stub_public_api
      end

      it 'matches expectations on show' do
        stub_private_api
        get :show, construct_params(id: account_admin_role.id)
        expect(response).to have_http_status(:ok)
        privs = Array(parsed_response.dig('role', 'privileges')).map(&:to_s)
        if expect_listed
          expect(privs).to include(*entity_privs)
        else
          expect(privs).not_to include(*entity_privs)
        end
      ensure
        stub_public_api
      end
    end

    shared_examples 'account admin entity privileges in public API' do |expect_listed:|
      let(:entity_privs) { %w[view_entities manage_entities] }

      it 'matches expectations on index' do
        stub_public_api
        get :index, controller_params
        expect(response).to have_http_status(:ok)
        admin_payload = parsed_response['roles'].find { |r| r['id'] == account_admin_role.id }
        expect(admin_payload).to be_present
        privs = Array(admin_payload['privileges']).map(&:to_s)
        if expect_listed
          expect(privs).to include(*entity_privs)
        else
          expect(privs).not_to include(*entity_privs)
        end
      end

      it 'matches expectations on show' do
        stub_public_api
        get :show, construct_params(id: account_admin_role.id)
        expect(response).to have_http_status(:ok)
        privs = Array(parsed_response.dig('role', 'privileges')).map(&:to_s)
        if expect_listed
          expect(privs).to include(*entity_privs)
        else
          expect(privs).not_to include(*entity_privs)
        end
      end
    end

    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      include_examples 'account admin entity privileges in private API', expect_listed: false
      include_examples 'account admin entity privileges in public API', expect_listed: false
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      include_examples 'account admin entity privileges in private API', expect_listed: true
      include_examples 'account admin entity privileges in public API', expect_listed: true
    end
  end
end
