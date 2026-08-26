# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::ApiChangeTemplatesController, type: :controller, v2_controller: true do
  include ChangeTemplateHelper
  include GroupHelper
  include SearchStubHelper
  include Itil::ChangeHelper
  include Itil::ChangeTemplateResponseHelper
  include WorkspaceHelper

  SEARCH_SUBJECT = 'Sample 1'

  before do
    setup
    @account.features.form_templates.create
    @change_template = create_chn_template({ name: 'Change Template Test 1', account_id: @account.id,
                                             accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                             itil_planning_section: {
                                               change_impact: { description_html: Faker::Lorem.paragraph },
                                               change_reason: { description_html: Faker::Lorem.paragraph}
                                             },
                                           })
    @other_change_template = create_chn_template({ name: SEARCH_SUBJECT, account_id: @account.id,
                                                   accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] } })
  end

  let(:invalid_change_template_id) { @account.change_templates.maximum(:id).to_i + 1 }

  it 'test_index_without_form_templates_feature' do
    @account.remove_feature(:form_templates)
    get :index, controller_params
    expect(response).to have_http_status(403)
    expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Form Templates'))
  end

  it 'test_index' do
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    index_response = JSON.parse(response.body)['change_templates']
    expect(index_response.any? { |template| template['id'] == @change_template.id }).to be_truthy
  end

  it 'test_index_with_template_ids' do
    get :index, controller_params(template_ids: "[#{@change_template.id}]")
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    index_response = JSON.parse(response.body)
    expect(index_response['meta']['max_template_count']).to eql(@account.change_templates.count)
    expect(index_response['change_templates'].any? { |template| template['id'] == @change_template.id }).to be_truthy
  end

  it 'test_index_with_template_ids_with_max_count_difference' do
    group = create_group(@account)
    options = { accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups], group_ids: [group.id] }}
    create_chn_template(options)
    get :index, controller_params(template_ids: "[#{@change_template.id}]")
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    index_response = JSON.parse(response.body)
    expect(index_response['change_templates'].count).to be < index_response['meta']['max_template_count']
  end

  it 'test_index_with_invalid_template_ids_format' do
    get :index, controller_params(template_ids: {invalid: [1, 2, 3]})
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('template_ids', 'Not an acceptable data format')])
  end

  it 'test_index_with_invalid_template_ids_html_format' do
    get :index, controller_params(template_ids: '1,2,3')
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('template_ids', 'Not an acceptable data format')])
  end

  # use_limit usecases in change templates index starts here.
  describe '# use_limit cases in change templates' do
    it 'test index with invalid use_limit' do
      get :index, params: controller_params(use_limit: '1')[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('use_limit', "It should be one of these values: 'true,false'")])

      get :index, params: controller_params(use_limit: 'truee')[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('use_limit', "It should be one of these values: 'true,false'")])
    end

    # TODO: This case should be enabled after this spec is migrated to ESM.
    it 'test index without use_limit should be considered as true' do
      (1..40).each do |i|
        create_chn_template({ name: "#{SEARCH_SUBJECT}_#{i}", account_id: @account.id, accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] } })
      end
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['change_templates'].count).to be(30)
    end

    # TODO: This case should be enabled after this spec is migrated to ESM.
    it 'test index with use_limit as true' do
      (1..40).each do |i|
        create_chn_template({ name: "#{SEARCH_SUBJECT}_#{i}", account_id: @account.id, accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] } })
      end
      get :index, params: controller_params(use_limit: 'true')[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['change_templates'].count).to be(30)
    end

    # TODO: This case should be enabled after this spec is migrated to ESM.
  end
  # use_limit usecases in change templates index ends here.

  it 'test_search' do
    stub_search_service_request([@other_change_template.id], 'formtemplate')
    get :search, controller_params(q: SEARCH_SUBJECT)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    search_response = JSON.parse(response.body)['change_templates']
    expect(search_response.length).to be(1)
    expect(search_response.first['id']).to eql(@other_change_template.id)
  end

  it 'test_show_with_invalid_id' do
    get :show, controller_params({ id: invalid_change_template_id })
    expect(response).to have_http_status(404)
  end

  it 'test_show_when_template_not_visible_to_user' do
    @account.remove_feature(:form_templates)
    allow_any_instance_of(Itil::FormTemplate).to receive(:visible_to_me?).and_return(false)
    get :show, controller_params({ id: @change_template.id })
    expect(response).to have_http_status(403)
  end

  it 'test show when include has invalid fields' do
    get :show, params: controller_params({ id: @change_template.id, include1: 'planning_fields' })[:params]
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

    ['planning_fields, 1', 'planning_fields, ', '*', 'planning_fields,abc', 'abc'].each do |include_value|
      get :show, params: controller_params({ id: @change_template.id, include: include_value })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  it 'test show when include planning_fields not passed' do
    get :show, params: controller_params({ id: @change_template.id })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(response_pattern(@change_template))
  end

  it 'test show with including planning_fields' do
    get :show, params: controller_params({ id: @change_template.id, include: 'planning_fields' })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(response_pattern(@change_template, 'planning_fields'))
  end

  it 'test show without any planning_fields in template' do
    get :show, params: controller_params({ id: @other_change_template.id, include: 'planning_fields' })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(response_pattern(@other_change_template, 'planning_fields'))
  end

  it 'test show with custom planning fields in change template' do
    change_template = create_chn_template({ name: 'Change Template Test 2', account_id: @account.id,
      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
      itil_planning_section: {
        change_impact: { description_html: Faker::Lorem.paragraph },
        change_reason: { description_html: Faker::Lorem.paragraph },
        change_plan: { description_html: Faker::Lorem.paragraph },
        backout_plan: { description_html: Faker::Lorem.paragraph },
        cfp_custom_test_plan: { description_html: Faker::Lorem.paragraph }
      }
    })
    get :show, params: controller_params({ id: change_template.id, include: 'planning_fields' })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(response_pattern(change_template, 'planning_fields'))
  ensure
    change_template&.destroy
  end

  it 'test_show_with_lookup_fields' do
    create_change_template_with_lookup_location_fields
    stub_private_api
    set_authorization_nil
    get :show, controller_params({ id: @change_template.id })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)).to match_json_expression(response_pattern(@change_template))
  ensure
    stub_public_api
  end

  it 'includes CI ids in template_data when itam_powered_from_device42 is enabled' do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
    @change_template.device42_cmdb_requests_attributes = ({asset_ids: '11', device_ids: '22', businessapp_ids: '33', resource_ids: '44'})
    @change_template.save!
    get :show, params: controller_params({ id: @change_template.id })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    body = JSON.parse(response.body)
    data = body.dig('change_template', 'template_data')
    expect(data['asset_ids']).to include(11)
    expect(data['device_ids']).to include(22)
    expect(data['businessapp_ids']).to include(33)
    expect(data['resource_ids']).to include(44)
  end

  it 'test_show_with_lookup_fields_for_mobile' do
    lf_field_agent = create_change_lookup_field(data_source: 2)
    template_data = {
      "#{lf_field_agent.name}": @agent.id
    }
    @change_template.template_data = ActionController::Parameters.new(@change_template.template_data.merge(template_data))
    @change_template.save
    stub_private_api
    set_authorization_nil
    allow_any_instance_of(Itil::ApiChangeTemplatesController).to receive(:is_native_mobile?).and_return(true)
    get :show, params: controller_params({ id: @change_template.id })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    response_hash = JSON.parse(response.body)
    expect(response_hash['change_template']['template_data']['custom_fields'].values.first.keys).to eq(%w[id value])
  ensure
    stub_public_api
  end

  private

  def create_change_template_with_lookup_location_fields
    lf_field = create_change_lookup_field(data_source: 0)
    create_change_lookup_field(data_source: 0)
    ms_lookup_field = create_change_multi_lookup_field(data_source: 0)
    ms_lookup_department_field = create_change_multi_lookup_field(data_source: 5)
    cmdb_location_id = @account.cmdb_locations.last.id.to_s
    template_data = {
      "#{lf_field.name}": cmdb_location_id,
      "#{ms_lookup_field.name}": cmdb_location_id,
      "#{ms_lookup_department_field.name}": @account.departments.first.id.to_s
    }
    @change_template.template_data = ActionController::Parameters.new(@change_template.template_data.merge(template_data))
    @change_template.save
  end
end
