require 'spec_helper'
require("#{Rails.root}/spec/support/account_helper.rb")
RSpec.describe MlServiceController, type: :controller, v2_controller: true do
  before { setup }
  before_all do
    @account.reset_feature_from_cache_variable
    unless @account.features_included?(:predictive_intelligence) then
      @account.features.predictive_intelligence.create
    end
    @account.features.ml_tfs.create unless @account.features_included?(:ml_tfs)
  end
  def set_account_and_token
    @accounts = Account.limit(3)
    request.env["HTTP_AUTHORIZATION"] = "Basic #{MlServiceConfig[:ml_tfs][:api_token]}"
  end
  def set_config_data
    default_fields = Helpdesk::MlTicketFieldSuggester::I18N_TFS_FIELDS.keys.map { |key| key.to_s }
    Config.ml_tfs = ({ fields: default_fields.dup, eligible_fields: default_fields, threshold: 'high', enabled: true })
  end
  def get_update_freddy_suggestions_input_param(account_id_arr)
    response = { 'data' => [], :format => 'json' }
    account_id_arr.each do |i|
      response['data'] << { 'account_id' => i, 'suggestions_types' => { 'similar_incidents' => 'ADD' } }
    end
    { params: response, format: 'json' }
  end

  # Base PI shape after ADD similar_incidents; persisted config also gets sts_enablement_time from Config callback.
  def get_update_freddy_suggestions_response(remove_suggestions = nil)
    response = {
      'ticket_response_suggestion' => {
        'similar_incidents' => { 'state' => true }
      }
    }
    if remove_suggestions.present?
      remove_suggestions.each do |key|
        response['ticket_response_suggestion'].delete(key)
      end
    end
    response
  end

  def cue_source
    @account.ticket_sources_from_cache.detect { |source| source.knowledge_cue? }
  end
  it "update freddy suggestions multiple" do
    set_account_and_token
    @account.make_current
    Config.destroy_predictive_intelligence!
    input_params = get_update_freddy_suggestions_input_param([@account.id])
    post(:update_freddy_suggestions_multiple, params: input_params[:params])
    response_data = JSON.parse(response.body).symbolize_keys
    @account.make_current
    expect(response_data[:status]).to(eq("Successfully added configs"))
    expected = get_update_freddy_suggestions_response.with_indifferent_access
    actual = Config.predictive_intelligence_config.with_indifferent_access
    actual_similar = actual.dig('ticket_response_suggestion', 'similar_incidents')
    expect(actual_similar).to include(expected.dig('ticket_response_suggestion', 'similar_incidents'))
    expect(actual_similar['sts_enablement_time']).to be_present
  end
  it "update freddy suggestions multiple with moretn 100 account" do
    input_array = []
    101.times { (input_array << @account.id) }
    set_account_and_token
    @account.make_current
    @account.features.predictive_intelligence.destroy!
    Config.destroy_predictive_intelligence!
    post(:update_freddy_suggestions_multiple, get_update_freddy_suggestions_input_param(input_array))
    response_data = JSON.parse(response.body).symbolize_keys
    @account.make_current
    expect(response.code).to(eq("400"))
  end
  it 'fails to update without pi feature and checks for invalid accounts' do
    set_account_and_token
    @account.make_current
    @account.features.predictive_intelligence.destroy!
    Config.destroy_predictive_intelligence!
    post(:update_freddy_suggestions_multiple, get_update_freddy_suggestions_input_param([@account.id]))
    response_data = JSON.parse(response.body).symbolize_keys
    @account.make_current
    expect(response_data[:failed_accounts].present?).to(eq(true))
  end
  it "update freddy suggestions with invalid input" do
    set_account_and_token
    @account.make_current
    Config.destroy_predictive_intelligence!
    input_param = get_update_freddy_suggestions_input_param([@account.id])
    input_param[:params]["data"][0]["suggestions_types"]["solution_article"] = "some random action"
    post(:update_freddy_suggestions_multiple, input_param)
    response_data = JSON.parse(response.body).symbolize_keys
    @account.make_current
    expected_response = { :failed_accounts => ([@account.id]) }
    expect(response_data).to(eq(expected_response))
    expect(Config.predictive_intelligence_config).to(be_nil)
  end
  it "update freddy suggestions with invalid account" do
    set_account_and_token
    @account.make_current
    Config.destroy_predictive_intelligence!
    input_param = get_update_freddy_suggestions_input_param([-@account.id])
    post(:update_freddy_suggestions_multiple, input_param)
    response_data = JSON.parse(response.body).symbolize_keys
    @account.make_current
    expected_response = { failed_accounts: ([-@account.id]) }
    expect(response_data).to(eq(expected_response))
  end
  it "throw error for invalid api token" do
    request.env["HTTP_AUTHORIZATION"] = "Basic sampletoken"
    post(:bulk_onboard, :format => "json")
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response_data[:code]).to(eq("access_denied"))
    expect(response_data[:message]).to(eq("You are not authorized to perform this action."))
  end
  it "throw error for nil params" do
    set_account_and_token
    post(:bulk_onboard, :format => "json")
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response_data[:code]).to(eq("bad_request"))
    expect(response_data[:message]).to(eq("Bad Request"))
  end
  it "throw error for empty fields on bulk" do
    set_account_and_token
    params = { :data => ([{ :account_id => -@account.id }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response_data[:error]).to(eq("Invalid fields"))
    expect(response_data[:accounts]).to(eq([-@account.id]))
  end
  it "throw error while using incorrect account id" do
    set_account_and_token
    params = { :data => ([{ :account_id => -@accounts[0].id, :fields => (["group_id", "category", "sub_category"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response_data[:error]).to(eq("Invalid fields"))
    expect(response_data[:accounts]).to(eq([-@accounts[0].id]))
  end
  it "add eligible fields for single account" do
    set_account_and_token
    set_config_data
    params = { :data => ([{ :account_id => @account.id, :fields => (["group_id", "category", "sub_category", "item_category"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    expect(response.body).to(eq(""))
    expect(response.status).to(eq(200))
    expect(Ml::TicketFieldSuggester::SendEligibilityEmail.jobs.size).to(eq(1))
  end
  it "update the eligible fields for single account" do
    set_account_and_token
    set_config_data
    Sidekiq::Worker.clear_all
    params = { :data => ([{ :account_id => @accounts[0].id, :fields => (["group_id", "category"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    expect(response.body).to(eq(""))
    expect(response.status).to(eq(200))
    expect(Ml::TicketFieldSuggester::SendEligibilityEmail.jobs.size).to(eq(1))
  end
  it "throw error for invalid and update for valid fields" do
    set_account_and_token
    set_config_data
    params = { :data => ([{ :account_id => @account.id, :fields => (["group_id", "category"]) }, { :account_id => -@account.id, :fields => (["group_id", "category", "sub_category"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response.status).to(eq(400))
    expect(response_data[:error]).to(eq("Invalid fields"))
    expect(response_data[:accounts]).to(eq([-@account.id]))
    @account.make_current
    expect(Config.ml_tfs_config[:eligible_fields]).to(include('group_id', 'category'))
  end
  it "email queue with only priority urgency impact for non forest plan" do
    set_account_and_token
    set_config_data
    Sidekiq::Worker.clear_all
    allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:blossom]))
    params = { :data => ([{ :account_id => @account.id, :fields => (["priority", "urgency", "impact"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    expect(response.body).to(eq(""))
    expect(response.status).to(eq(200))
    expect(Ml::TicketFieldSuggester::SendEligibilityEmail.jobs.size).to(eq(0))
  end
  it "email queue with priority urgency impact and one more field for non forest plan" do
    set_account_and_token
    set_config_data
    Sidekiq::Worker.clear_all
    allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:blossom]))
    params = { :data => ([{ :account_id => @account.id, :fields => (["priority", "urgency", "impact", "group_id"]) }]), :format => "json" }
    post(:bulk_onboard, params: construct_params(params)[:params])
    expect(response.body).to(eq(""))
    expect(response.status).to(eq(200))
    expect(Ml::TicketFieldSuggester::SendEligibilityEmail.jobs.size).to(eq(1))
  end

  it 'add eligible fields and custom_fields for single account and send email for first time bulk_onboard call' do
    set_account_and_token
    set_config_data
    allow_any_instance_of(Account).to(receive(:mee_tfs_v2_ui_erm?)).and_return(true)
    params = {
      data: [
        {
          account_id: @account.id,
          fields: [
            { name: 'priority', model_trained: true, training_issue: nil },
            { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
            { name: 'impact', model_trained: false, training_issue: 'insufficient_data' },
            { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
            { name: 'category', model_trained: true, training_issue: nil }
          ],
          custom_fields: [
            { name: 'custom_field1', model_trained: false, training_issue: 'misc_error' },
            { name: 'custom_field2', model_trained: true, training_issue: nil }
          ]
        }
      ],
      format: 'json'
    }
    post(:bulk_onboard, params: params)
    expect(response.body).to(eq(''))
    expect(response.status).to(eq(200))
    expect(Ml::TicketFieldSuggester::SendEligibilityEmail.jobs.size).to(eq(1))
  end

  it 'add eligible fields and custom_fields for single account and do not send email after first time bulk_onboard call' do
    set_account_and_token
    allow_any_instance_of(Account).to(receive(:mee_tfs_v2_ui_erm?)).and_return(true)

    initial_config = {
      fields: %w[priority urgency],
      trained_data: [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' }
      ],
      threshold: 'high',
      enabled: true
    }

    # Stub the ml_tfs getter and setter
    allow(Config).to receive(:ml_tfs).and_return(double(config: initial_config, save: true))
    allow(Config).to receive(:ml_tfs=).with(hash_including(:fields, :trained_data))

    params = {
      data: [
        {
          account_id: @account.id,
          fields: %w[priority urgency impact group_id category],
          custom_fields: %w[custom_field1 custom_field2]
        }
      ],
      format: 'json'
    }
    post(:bulk_onboard, params: params)
    expect(response.body).to(eq(''))
    expect(response.status).to(eq(200))
  end

  it 'add trained data to config ml_tfs when all TFSV2 flags disabled' do
    set_account_and_token
    allow(Config).to receive(:ml_tfs).and_return(nil)
    allow_any_instance_of(Account).to(receive(:mee_tfs_v2_ui_erm?)).and_return(false)
    params = {
      data: [
        {
          account_id: @account.id,
          fields: %w[priority impact urgency],
          custom_fields: []
        }
      ],
      format: 'json'
    }
    post(:bulk_onboard, params: params)
    expect(response.body).to(eq(''))
    expect(response.status).to(eq(200))
  end

  it 'filter email fields for v1 payload' do
    set_account_and_token
    set_config_data
    allow_any_instance_of(Account).to receive(:mee_tfs_v2_erm?).and_return(false)
    params = {
      data: [
        {
          account_id: @account.id,
          fields: %w[priority impact]
        }
      ],
      format: 'json'
    }
    post(:bulk_onboard, params: params)
    expect(response.body).to(eq(''))
    expect(response.status).to(eq(200))
  end

  it 'update ml tfs attribute for a ticket using predic api' do
    set_account_and_token
    allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
    allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
    enabled_fields_arr = %w[priority urgency impact group_id category sub_category item_category custom_field1 custom_field2]
    allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, threshold: 'high', enabled: true })

    default_fields = [
      {
        name: 'priority',
        value: 'High'
      },
      {
        name: 'urgency',
        value: 'High'
      },
      {
        name: 'impact',
        value: 'High'
      },
      {
        name: 'group_id',
        value: '13000279945'
      },
      {
        name: 'category',
        value: 'Hardware'
      },
      {
        name: 'sub_category',
        value: 'Computer'
      },
      {
        name: 'item_category',
        value: 'Mac'
      }
    ].map(&:with_indifferent_access)
    custom_fields = [
      {
        name: 'custom_field1',
        value: 'First Choice'
      },
      {
        name: 'custom_field2',
        value: 'Second Choice'
      }
    ].map(&:with_indifferent_access)

    post(:ticket_field_prediction, params: { data: { account_id: @account.id, ticket_id: 1, default_fields: default_fields, custom_fields: custom_fields, format: 'json' }})
    expect(response.body).to(eq(''))
    expect(response.status).to eq(200)
  end

  it 'returns tfs config' do
    set_account_and_token
    enabled_fields_arr = %w[priority urgency impact group_id category sub_category item_category custom_field1 custom_field2]
    allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, threshold: 'high', enabled: true })
    @request.headers['account-id'] = @account.id
    get :tfs_config, format: :json
    expect(response.status).to eq(200)
    expect(JSON.parse(response.body).dig('fields')).not_to include('custom_field1', 'custom_field2')
  end

  it 'returns empty tfs config' do
    set_account_and_token
    allow(Config).to receive(:ml_tfs_config).and_return(nil)
    @request.headers['account-id'] = @account.id
    get :tfs_config, format: :json
    expect(response.status).to eq(200)
    expect(JSON.parse(response.body).dig('fields')).to eq([])
  end

  it 'returns tfs config with custom fields' do
    set_account_and_token
    enabled_fields_arr = %w[priority urgency impact group_id category sub_category item_category custom_field1 custom_field2]
    allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, threshold: 'high', enabled: true })
    allow_any_instance_of(Account).to receive(:mee_tfs_custom_fields?).and_return({ fields: enabled_fields_arr, threshold: 'high', enabled: true })
    @request.headers['account-id'] = @account.id
    get :tfs_config, format: :json
    expect(response.status).to eq(200)
    expect(JSON.parse(response.body).dig('fields')).to include('custom_field1', 'custom_field2')
  end

  it "onboard kbase insights with valid accounts" do
    set_account_and_token
    enable_default_feature(:kbase_insights)
    params = { data: { account_ids: [@account.id] }, format: 'json' }
    post(:onboard_kbase_insights, params: construct_params(params)[:params])
    expect(response.status).to(eq(200))
    res = JSON.parse(response.body)
    expect(res['invalid_accounts']).to(be_empty)
    expect(true).to(eq(cue_source.present?))
  ensure
    disable_default_feature(:kbase_insights)
    cue_source.delete if cue_source.present?
  end
  it "onboard kbase insights with invalid accounts" do
    disable_default_feature(:kbase_insights)
    set_account_and_token
    random_acc_id = rand(10000000)
    params = { :data => ({ :account_ids => ([@account.id, random_acc_id]) }), :format => "json" }
    post(:onboard_kbase_insights, params: construct_params(params)[:params])
    expect(response.status).to(eq(207))
    res = JSON.parse(response.body)
    expect([@account.id, random_acc_id].sort).to(eq(res["invalid_accounts"].sort))
  end
  it "knowledge cue refresh for valid accounts" do
    begin
      (enable_default_feature(:kbase_insights_onboard)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        set_account_and_token
        params = { :data => ({ :account_id => @account.id, :refresh_time => Time.now.iso8601 }), :format => "json" }
        post(:refresh_cues, params: construct_params(params)[:params])
        expect(response.status).to(eq(200))
      end)
    ensure
      disable_default_feature(:kbase_insights_onboard)
    end
  end
  it "knowledge cue refresh for invalid accounts" do
    begin
      set_account_and_token
      enable_default_feature(:kbase_insights_onboard)
      params = { data: { account_id: rand(10_000_000), refresh_time: Time.now.iso8601 }, format: 'json' }
      post(:refresh_cues, params: params)
      expect(response.status).to(eq(400))
    ensure
      disable_default_feature(:kbase_insights_onboard)
    end
  end
  it 'returns 400 when kbase_insights_onboard feature is disabled' do
    set_account_and_token
    disable_default_feature(:kbase_insights_onboard)
    params = { data: { account_id: @account.id, refresh_time: Time.now.iso8601 }, format: 'json' }
    post(:refresh_cues, params: params)
    expect(response.status).to(eq(400))
  end
  it "onboard kbase insights with error in source" do
    ticket_sources_association_double = double('ticket_sources')
    source_double = instance_double('TicketSource').as_null_object
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:ticket_sources_from_cache).and_return([])
    allow(@account).to receive(:ticket_sources).and_return(ticket_sources_association_double)
    allow(ticket_sources_association_double).to receive(:build).and_return(source_double)
    allow(source_double).to receive(:save!).and_raise(ActiveRecord::RecordInvalid)
    set_account_and_token
    enable_default_feature(:kbase_insights)
    params = { data: { account_ids: [@account.id] }, format: 'json' }
    post(:onboard_kbase_insights, params: construct_params(params)[:params])
    expect(false).to(eq(cue_source.present?))
  ensure
    disable_default_feature(:kbase_insights)
  end
end
