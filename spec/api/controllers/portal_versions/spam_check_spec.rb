# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: "_", format: :json }
  end
  it "spam content meta refresh" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ head: "<meta http-equiv='refresh'>" }), pages: ({}) })))
    assert_response(:forbidden)
    expect(I18n.t("flash.portal.update.restrict_spam")).to(eq(JSON.parse(response.body)["message"]))
  end
  it "spam content meta refresh with url" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ head: "<meta content='5; url=https://freshworks.com' http-equiv='refresh'>" }), pages: ({}) })))
    assert_response(:forbidden)
    expect(I18n.t("flash.portal.update.restrict_spam")).to(eq(JSON.parse(response.body)["message"]))
  end
  it "spam content meta location" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ head: "<meta http-equiv='location' content='5; url=https://freshworks.com'>" }), pages: ({}) })))
    assert_response(:forbidden)
    expect(I18n.t("flash.portal.update.restrict_spam")).to(eq(JSON.parse(response.body)["message"]))
  end
  it "spam content script tag" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ head: "<script>alert('kani')</script>" }), pages: ({}) })))
    assert_response(:forbidden)
    expect(I18n.t("flash.portal.update.restrict_spam")).to(eq(JSON.parse(response.body)["message"]))
  end
  it "draft without spam content" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ pages: ({ portal_home: "<h1>Welcome</h1>" }), template: ({}) })))
    assert_response(:ok)
  end
  it "draft with default card script in head" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ head: "<script data-ce-id=\"default-cards-script\"> CARDS = [{\"text\":\"Solutions\",\"src\":\"ficon-knowledge-base\",\n      \"url\":\"/support/solutions\", \"class\":\"solution\",\"img\":\"/images/portal_v2/solutions.svg\", \"title\":customTranslate(\"portal.card.solution.title\")}] </script>" }), pages: ({}) })))
    assert_response(:forbidden)
  end
  it "draft with default card script in footer" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ footer: "<script data-ce-id=\"default-cards-script\"> CARDS = [{\"text\":\"Solutions\",\"src\":\"ficon-knowledge-base\",\n      \"url\":\"/support/solutions\", \"class\":\"solution\",\"img\":\"/images/portal_v2/solutions.svg\", \"title\":customTranslate(\"portal.card.solution.title\")}] </script>" }), pages: ({}) })))
    assert_response(:ok)
  end
  it "draft with script in footer" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ footer: "<script data-ce-ids=\"custom-cards-script\"> CARDS = [{\"text\":\"Solutions\",\"src\":\"ficon-knowledge-base\",\n      \"url\":\"/support/solutions\", \"class\":\"solution\",\"img\":\"/images/portal_v2/solutions.svg\", \"title\":customTranslate(\"portal.card.solution.title\")}] </script>" }), pages: ({}) })))
    assert_response(:forbidden)
  end
  it "draft with meta tag in footer" do
    stub_portal_designer_feature_rspec
    stub_portal_feature_rspec
    create_draft(admin)
    post(:draft, construct_params(content: ({ template: ({ footer: "<meta http-equiv='location' content='5; url=https://freshworks.com'> <meta http-equiv='refresh' content='0; url=https://freshworks.com'>" }), pages: ({}) })))
    assert_response(:forbidden)
    expect(I18n.t("flash.portal.update.restrict_spam")).to(eq(JSON.parse(response.body)["message"]))
  end

end
