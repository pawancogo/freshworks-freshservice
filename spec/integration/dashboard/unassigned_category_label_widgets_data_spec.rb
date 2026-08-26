# frozen_string_literal: true
require_relative '../../integration_spec_helper'

DASHBOARDS_PATH = '/api/_/dashboards'
UNASSIGNED_ES_COUNT = {
  'total' => 3,
  'results' => [{ 'value' => '0', 'count' => 3 }]
}.freeze

::RSpec.describe 'Dashboard ES widget unassigned category bucket label', type: :request do
  include ::Dashboard::Constants

  let(:agent) { @agent }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:custom_dashboard)
      enable_feature(:team_dashboard)
    end
    headers['HTTP_COOKIE'] = generate_cookie(agent)
    stub_unassigned_category_es_count
    @dashboard_id = create_category_barchart_dashboard!
  end

  after do
    make_account_current do
      disable_feature(:custom_dashboard) if Account.current.features_included?(:custom_dashboard)
      disable_feature(:team_dashboard) if Account.current.features_included?(:team_dashboard)
    end
    Account.reset_current_account
    Thread.current[:workspace] = nil
  end

  def stub_unassigned_category_es_count
    # SearchServiceTrendCount is instantiated inside Dashboard::Widgets during widget data computation;
    # the instance is not accessible from the spec, so allow_any_instance_of is required.
    count_result = { 'results' => { '0' => UNASSIGNED_ES_COUNT } }
    allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return(count_result)
  end

  def create_category_barchart_dashboard!
    post(
      DASHBOARDS_PATH,
      params: {
        version: 'private',
        board: {
          name: "Unassigned category label #{SecureRandom.hex(4)}",
          widgets: [{
            name: 'Tickets by Category',
            type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'],
            module_type: ::Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
            width: 2,
            height: 3,
            x: 0,
            y: 0,
            config_data: {
              filter_id: 'all_tickets',
              category: 'category'
            }
          }],
          visibility: {
            visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
          }
        }
      },
      headers: headers,
      as: :json
    )

    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
    parsed_response.dig('dashboard', 'id')
  end

  def fetch_widgets_data_for_language(language)
    user = agent
    previous_user_language = user.language
    user.update_column(:language, language)
    user.reload

    get(
      "#{DASHBOARDS_PATH}/#{@dashboard_id}/widgets_data",
      params: { type: 'es_widget', version: 'private' },
      headers: headers.merge('HTTP_COOKIE' => generate_cookie(user))
    )

    expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
    expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
    parsed_response
  ensure
    user&.update_column(:language, previous_user_language)
  end

  def unassigned_bucket(body)
    body.fetch('widgets').first.fetch('widget_data').fetch('chart_details').find { |bucket| bucket['id'] == -1 }
  end

  describe 'GET /api/_/dashboards/:id/widgets_data?type=es_widget' do
    it 'returns Ingen wording for Norwegian agents (not plain_no Nei)', testID: 'TC-61828301' do
      body = fetch_widgets_data_for_language('nb-NO')
      category_label = body['widgets'].first['widget_data']['category_label']
      bucket = unassigned_bucket(body)

      expect(bucket['label']).to eq(
        Dashboard::Widgets::CommonMethods.get_unassigned_label('default_category', category_label)
      )
      expect(bucket['label']).to start_with('Ingen')
      expect(bucket['label']).not_to start_with(I18n.t('plain_no', locale: :'nb-NO'))
    end

    it 'returns dedicated unassigned_field_label copy for English agents', testID: 'TC-61828302' do
      body = fetch_widgets_data_for_language('en')
      category_label = body['widgets'].first['widget_data']['category_label']
      bucket = unassigned_bucket(body)

      expect(bucket['label']).to eq(
        Dashboard::Widgets::CommonMethods.get_unassigned_label('default_category', category_label)
      )
      expect(bucket['label']).to eq(
        I18n.t('helpdesk.dashboard.summary.unassigned_field_label', label: category_label, locale: :en)
      )
    end

    it 'returns plain_no concatenation for French agents when locale has no dedicated key', testID: 'TC-61828303' do
      body = fetch_widgets_data_for_language('fr')
      category_label = body['widgets'].first['widget_data']['category_label']
      bucket = unassigned_bucket(body)

      expect(bucket['label']).to eq(
        Dashboard::Widgets::CommonMethods.get_unassigned_label('default_category', category_label)
      )
      expect(bucket['label']).to eq("#{I18n.t('plain_no', locale: :fr)} #{category_label}")
    end
  end
end
