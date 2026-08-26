# frozen_string_literal: true
require 'webmock'
require 'webmock/rspec'

require 'support/fake_formserv'
require 'support/fake_central_serv'
require 'support/fake_analytics'
require 'support/fake_emailserv'
require 'support/fake_kairos_service'
require 'support/fake_legoserv'
require 'support/fake_status_page_service'
require 'support/fake_journey_service'
require 'support/fake_fcm'
require 'support/fake_hypertrail_service'
require 'support/fake_surveyserv'

allowed = ['events.pagerduty.com', 'localhost.freshgenie.com', 'localhost', 'fdadmintest.freshmarketeer.com', 'freshdesk.atlassian.com', 'www.googleapis.com', 'gapi-fa-dev-staging.freshcloud.io', 'accapi-fa-dev-staging.freshcloud.io', 'dynamodb.us-east-1.amazonaws.com', 'freshgenie-test.chargebee.com', 'freshgenie-eur-test.chargebee.com', 'freshgenie-aud-test.chargebee.com', 'freshgenie-gbp-test.chargebee.com', 'api.sendgrid.com', 'freshapps-global-api-2-661604820.us-east-1.elb.amazonaws.com', 'slack.com', 'fstools.freshasset.com', 'appcenter.intuit.com', 'freshdeskdemo01.demo.sugarcrm.com', 'www.yammer.com', 'www.pivotaltracker.com', 'freshservice.com', 'freshbugs.atlassian.net', 'https://developers.freshservice.com', 'eupod1.freshgenie.com', 'localhost.freshservice-dev.com:4000', 'hypertrail-staging.freshworksapi.com', 'http://antispam-staging.freshdesk.com', 'lambda.us-east-1.amazonaws.com', 'mailservice.freshpo.com', 'api.freshchannel.freshpo.com', 'system42-serv.staging.freddyproject.com', 'http://169.254.169.254', 'sns.us-east-1.amazonaws.com']

allowed << '.*.freshworks360.io'
allowed << 'sts.us-east-1.amazonaws.com'
allowed << 'admin.intfreshbots.com'
allowed << '.*.freshid.io'
allowed << 'lego-stage.freshworksapi.com' unless EnvHelper.mock_lego?
allowed << '.*freshworks.dev'
allowed << '.*freshworks.com'
allowed << 'outlook.office.com'
allowed << 'fserv-local-us-east-1-test-bucket.s3.fserv.com'
allowed << 'gapi-staging.freshcloud.io'
allowed << 'api.fconstage.io'
allowed << 'loadtesting-freshchannel.inboxgrader.com'
allowed << 'product-updates.fwitbizappstech.com/dev'
allowed << 'dummy.restapiexample.com'
allowed << 'central-staging.freshworksapi.com' unless EnvHelper.mock_central?
allowed << 'mailservice.email-stag.com' unless EnvHelper.mock_email?
allowed << 'scheduler-staging.freshworksapi.com' unless EnvHelper.mock_kairos?
allowed << 'staging.freshreportsdev.com' unless EnvHelper.mock_analytics?
allowed << 'fcm-staging.freshworksapi.com' unless EnvHelper.mock_fcm?
allowed_s3 = allowed.dup.concat(['fs-attachment-test.s3.amazonaws.com', 'fs-probe-staging.s3.amazonaws.com', 'assets-discovery.s3.amazonaws.com', 'fserv-stag-us-east-1-freshservice-staging.s3.amazonaws.com', 'fs-staging-email-temp-attachments.s3.amazonaws.com', 'staging-sidekiq-payload-us.s3.amazonaws.com'])

def with_net_connect_allowed
  WebMock.allow_net_connect!
  yield
ensure
  enable_webmock
end

WEBMOCK_ALLOWED_HOSTS = lambda do |uri|
  allowed.any? do |site|
    site.include?(uri.host) || uri.host.match(site)
  end
end

def enable_webmock
  WebMock.disable_net_connect!(
    {
      allow_localhost: true,
      allow: WEBMOCK_ALLOWED_HOSTS
    }
  )
end

WEBMOCK_ALLOWED_HOSTS_S3 = lambda do |uri|
  allowed_s3.any? do |site|
    site.include?(uri.host) || uri.host.match(site)
  end
end
def enable_webmock_s3
  WebMock.disable_net_connect!(
    {
      allow_localhost: true,
      allow: WEBMOCK_ALLOWED_HOSTS_S3
    }
  )
end
def stub_fake_services
  stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
  stub_request(:any, /fcm-staging.freshworksapi.com/).to_rack(FakeFcm)
  stub_request(:any, /freshidtest.local.dev/).to_rack(FakeFreshid)
  stub_request(:any, /central-staging.freshworksapi.com/).to_rack(FakeCentralServ) if EnvHelper.mock_central?
  stub_request(:any, /mailservice.email-stag.com/).to_rack(FakeEmailServ) if EnvHelper.mock_email?
  stub_request(:any, /scheduler-staging.freshworksapi.com/).to_rack(FakeKairosService) if EnvHelper.mock_kairos?
  stub_request(:any, /lego-stage.freshworksapi.com/).to_rack(FakeLegoServ) if EnvHelper.mock_lego?
  stub_request(:any, /staging.freshreportsdev.com/).to_rack(FakeAnalytics) if EnvHelper.mock_analytics?
  stub_request(:any, /localhost:6789/).to_rack(FakeStatusPageService) if EnvHelper.mock_status_page?
  stub_request(:any, /freshservice\.ms\.us-east-1\.edge/).to_rack(FakeJourneyService) if EnvHelper.mock_journey?
  stub_request(:any, /hypertrail-staging\.freshworksapi\.com/).to_rack(FakeHypertrailService) if EnvHelper.mock_hypertrail?
  stub_request(:any, /surveyserv-internal-sandbox\.freshworksapi\.com/).to_rack(FakeSurveyserv)
end

RSpec.configure do |config|
  config.before(:context) do
    stub_fake_services
  end

  config.before(:example) do
    stub_fake_services
    S3Helper.enable_s3_stubs
    # Stub S3 presigned URL downloads to serve content from in-memory $s3_buckets
    stub_request(:get, /\.s3(\.[a-z0-9-]+)?\.amazonaws\.com/).to_return do |request|
      host = request.uri.host
      bucket = host.split(/\.s3(\.[a-z0-9-]+)?\.amazonaws\.com/).first
      key = URI.decode_www_form_component(request.uri.path.sub(%r{^/}, ''))
      obj = $s3_buckets.dig(bucket, key)
      if obj
        { status: 200, body: obj[:body], headers: { 'Content-Type' => 'application/octet-stream' } }
      else
        { status: 404, body: 'Not Found' }
      end
    end
  end
end

enable_webmock
