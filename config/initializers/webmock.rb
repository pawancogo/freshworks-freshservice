# frozen_string_literal: true

# re-registering formserv stub in reset to avoid Unregistered stub errors in before(:all) and after(:all) context
WebMock.class_eval do
  # This is a monkey-patch of reset! method of Webmock with Formserv stub added additionally
  def self.reset!
    WebMock::RequestRegistry.instance.reset!
    WebMock::StubRegistry.instance.reset!
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv) if EnvHelper.mock_formserv?
    stub_request(:any, /central-staging.freshworksapi.com/).to_rack(FakeCentralServ) if EnvHelper.mock_central?
    stub_request(:any, /mailservice.email-stag.com/).to_rack(FakeEmailServ) if EnvHelper.mock_email?
    stub_request(:any, /scheduler-staging.freshworksapi.com/).to_rack(FakeKairosService) if EnvHelper.mock_kairos?
    stub_request(:any, /lego-stage.freshworksapi.com/).to_rack(FakeLegoServ) if EnvHelper.mock_lego?
    stub_request(:any, /staging.freshreportsdev.com/).to_rack(FakeAnalytics) if EnvHelper.mock_analytics?
    stub_request(:any, /freshservice\.ms\.us-east-1\.edge/).to_rack(FakeJourneyService) if EnvHelper.mock_journey?
    stub_request(:any, /fcm-staging.freshworksapi.com/).to_rack(FakeFcm) if EnvHelper.mock_fcm?
    stub_request(:any, /surveyserv-internal-sandbox\.freshworksapi\.com/).to_rack(FakeSurveyserv) if EnvHelper.mock_surveyserv?
  end
end if Rails.env.test?
