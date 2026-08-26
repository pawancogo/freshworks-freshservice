# frozen_string_literal: true
require 'spec_helper'
RSpec.describe LanguagesController, type: :controller, v2_controller: true do
  before { setup }
  before_all do
    @primary_language = @account.language
    additional = @account.account_additional_settings
    additional.supported_languages = %w[es ru-RU]
    additional.save
    @supported_languages = @account.supported_languages
    @account.features.msp_plugin.create
    @account.enable_skip_portal_cname_chk!
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      @test_portal = FactoryBot.build(:portal, name: Faker::Lorem.characters(number: 30), account_id: @account.id, portal_url: ("#{Faker::Internet.domain_name}.com"), preferences: ({}), department_id: @account.departments.first.id, language: 'fr')
      @test_portal.save
      @test_portal.reload
    end
  end

  def detect_message_params(overrides = {})
    ActionController::Parameters.new(
      {
        ref: {
          entity: 'ticket',
          entity_id: '1',
          id: '97505218-b1cc-448e-af03-76f60b8251b2'
        },
        text: '你好&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; 你叫什么名字？&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;'
      }.deep_merge(overrides)
    )
  end
  def lang_detect_params(overrides = {})
    {
      context: ActionController::Parameters.new({
        channel_name: 'detect_610001564_22774_b9a1bb8c-df80-412c-b968-a650af525d12',
        context_type: 'lang_detect',
        ti: '97505218-b1cc-448e-af03-76f60b8251b2'
      }),
      messages: [detect_message_params]
    }.deep_merge(overrides)
  end
  def lang_translate_message_params(overrides = {})
    ActionController::Parameters.new(
      {
        ref: {
          id: '24e34f81-e854-4815-b414-2916b5abd938'
        },
        to: 'fr',
        texts: [
          '你好 你叫什么名字？'
        ]
      }.deep_merge(overrides)
    )
  end
  def lang_translate_params(overrides = {})
    {
      context: ActionController::Parameters.new({
        channel_name: 'detect_610001564_22774_b9a1bb8c-df80-412c-b968-a650af525d12',
        context_type: 'lang_detect',
        ti: '97505218-b1cc-448e-af03-76f60b8251b2'
      }),
      messages: [lang_translate_message_params]
    }.deep_merge(overrides)
  end
  def enable_copilot_for_agent
    allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot, anything, anything).and_return(true)
  end
  def disable_copilot_for_agent
    allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot, anything, anything).and_return(false)
  end
  def enable_freddy_translations
    allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
  end
  def disable_freddy_translations
    allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(false)
  end
  it "get primary language without portal id" do
    get(:index, controller_params)
    response_data = JSON.parse(response.body)
    expect(response_data["languages"].first["id"]).to(eq(@primary_language))
    expect(response_data["languages"].first["primary"]).to(eq(true))
    assert_response(200)
  end
  it "get primary language with portal id" do
    get(:index, controller_params(:portal_id => @test_portal.id))
    response_data = JSON.parse(response.body)
    expect(response_data["languages"].first["id"]).to(eq(@test_portal.language))
    expect(response_data["languages"].first["primary"]).to(eq(true))
    assert_response(200)
  end
  it "get primary language with invalid portal id" do
    get(:index, controller_params(:portal_id => 0))
    response_data = JSON.parse(response.body)
    expect("There is no record matching the id: 0").to(eq(response_data["message"]))
    assert_response(404)
  end
  it "get list of languages with portal id" do
    get(:index, controller_params(:portal_id => @test_portal.id, :supported => true))
    response_data = JSON.parse(response.body)
    assert_response(200)
    expect(response_data["languages"].map { |lang| lang["id"] }).to(eq(([@test_portal.language] + @supported_languages)))
  end
  it "get list of languages without portal id" do
    get(:index, controller_params(:supported => true))
    response_data = JSON.parse(response.body)
    assert_response(200)
    expect(response_data["languages"].map { |lang| lang["id"] }).to(eq(([@primary_language] + @supported_languages)))
  end
  describe '#detect' do
    context 'when agent does not have freddy_copilot privilege' do
      it 'returns forbidden' do
        log_in(@agent)
        disable_copilot_for_agent
        post :detect, params: {}, format: 'json'
        expect(JSON.parse(response.body)).to eq({'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.'})
        expect(response).to have_http_status(:forbidden)
      end
    end
    context 'when agent has freddy_copilot privilege' do
      context 'when translations is disabled' do
        it 'returns forbidden' do
          log_in(@agent)
          enable_copilot_for_agent
          disable_freddy_translations
          post :detect, params: {}, format: 'json'
          expect(JSON.parse(response.body)).to eq({'code' => 'require_feature', 'message' => 'The freddy_copilot feature(s) is/are not supported in your plan. Please upgrade your account to use it.'})
          expect(response).to have_http_status(:forbidden)
        end
      end
      context 'when translations is enabled' do
        context 'when only valid detect params are passed' do
          it 'the params are passed to Language::DetectAsync handler' do
            log_in(@agent)
            enable_copilot_for_agent
            enable_freddy_translations
            lang_detect_param_message = lang_detect_params[:messages][0]['text']&.gsub('&nbsp;', ' ')&.squish
            allow(Language::DetectAsync).to receive(:new).with(params: lang_detect_params(messages: [detect_message_params(text: lang_detect_param_message)])).and_return(double('Detect', call: {}))
            post :detect, format: 'json', params: lang_detect_params
            expect(response).to have_http_status(:accepted)
          end

          it 'the params are passed message as nil to Language::DetectAsync handler' do
            log_in(@agent)
            enable_copilot_for_agent
            enable_freddy_translations
            allow(Language::DetectAsync).to receive(:new).with(params: lang_detect_params(messages: [detect_message_params(text: nil)])).and_return(double('Detect', call: {}))
            post :detect, format: 'json', params: lang_detect_params(messages: [detect_message_params(text: nil)])
            expect(response).to have_http_status(:accepted)
          end
        end
        context 'when extra params are passed' do
          it 'only valid detect params are passed to Language::DetectAsync handler' do
            log_in(@agent)
            enable_copilot_for_agent
            enable_freddy_translations
            detect_with_extra_params = lang_detect_params(dummy: :dummy)
            lang_detect_param_message = lang_detect_params[:messages][0]['text']&.gsub('&nbsp;', ' ')&.squish
            allow(Language::DetectAsync).to receive(:new).with(params: lang_detect_params(messages: [detect_message_params(text: lang_detect_param_message)])).and_return(double('Detect', call: {}))
            post :detect, format: 'json', params: detect_with_extra_params
            expect(response).to have_http_status(:accepted)
          end
        end
      end
    end

  end
  describe '#translate' do
    context 'when agent does not have freddy_copilot privilege' do
      it 'returns forbidden' do
        log_in(@agent)
        disable_copilot_for_agent
        post :translate, params: {}, format: 'json'
        expect(JSON.parse(response.body)).to eq({'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.'})
        expect(response).to have_http_status(:forbidden)
      end
    end
    context 'when agent has freddy_copilot privilege' do
      context 'when translations is disabled' do
        it 'returns forbidden' do
          log_in(@agent)
          disable_copilot_for_agent
          enable_freddy_translations
          post :translate, params: {}, format: 'json'
          expect(response).to have_http_status(:forbidden)
        end
      end
      context 'when translations is enabled' do
        context 'when only valid detect params are passed' do
          it 'the params are passed to Language::DetectAsync handler' do
            log_in(@agent)
            enable_copilot_for_agent
            enable_freddy_translations
            allow(Language::TranslateAsync).to receive(:new).with(params: lang_translate_params).and_return(double('Translate', call: {}))
            post :translate, format: 'json', params: lang_translate_params
            expect(response).to have_http_status(:accepted)
          end
        end
        context 'when extra params are passed' do
          it 'only valid detect params are passed to Language::DetectAsync handler' do
            log_in(@agent)
            enable_copilot_for_agent
            enable_freddy_translations
            lang_translate_with_extra_params = lang_translate_params(dummy: :dummy)
            allow(Language::TranslateAsync).to receive(:new).with(params: lang_translate_params).and_return(double('Translate', call: {}))
            post :translate, format: 'json', params: lang_translate_with_extra_params
            expect(response).to have_http_status(:accepted)
          end
        end
      end
    end
  end
end
