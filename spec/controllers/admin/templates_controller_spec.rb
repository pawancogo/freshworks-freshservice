# frozen_string_literal: true
require 'spec_helper'

describe Admin::TemplatesController do
  include PortalVersionsHelpers
  setup :activate_authlogic

  before(:each) do
    login_admin
    @account.reload
  end

  it "should render the show page" do
    @agent.make_current
    get :show, params: { portal_id: @account.main_portal.id }
    assigns(:portal_template).should_not be_nil
    assigns(:portal).should be_eql(@account.main_portal)
  end

  it "should update the portal with the customized changes" do
    color = "##{SecureRandom.hex(3)}"
    updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
    put :update, params: { portal_id: @account.main_portal.id,
                 portal_tab: "preferences",
                 portal_template: { preferences: updated_preferences }}
    @account.main_portal.template.get_draft.preferences["bg_color"].should be_eql(color)
  end

  it "should update and publish the portal with the customized changes" do
    color = "##{SecureRandom.hex(3)}"
    updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
    expect_any_instance_of(Portal::Template).to receive(:increment_version).at_least(:once)
    put :update, params: { portal_id: @account.main_portal.id,
                 portal_tab: "preferences",
                 publish_button: "Save and Publish",
                 portal_template: { preferences: updated_preferences }}
    @account.reload
    @account.main_portal.template.get_draft.should be_nil
    @account.main_portal.template.preferences[:bg_color].should be_eql(color)
  end

  describe 'API V1 deprecation' do
    context 'when content contains v1 api' do
      it "update the portal and preview it for users who dont use v1" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               preview_button: "Preview",
                               portal_template: { header: "fs.com/itil/problems.json" }}
        @account.reload
        expect(@account.main_portal.template.get_draft.header).to be_eql("fs.com/itil/problems.json")
      end

      it "do not update the portal for users who dont use v1 with erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/itil/changes.json" }}
        @account.reload
        expect(@account.main_portal.template.header).to_not be_eql("fs.com/itil/changes.json")
      end

      it "update the portal for users who dont use v1 with erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/itil/changes.json" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/itil/changes.json")
      end

      it "update the portal for users who use v1 with erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               proceed_with_api_v1: true,
                               portal_template: { header: "fs.com/itil/changes.json" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/itil/changes.json")
      end

      it "update the portal for users who use v1 with erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/itil/changes.json" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/itil/changes.json")
      end
    end

    context 'when content does not contains v1 api' do
      it "update the portal for users who dont use v1 with erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/api/v2/changes" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/api/v2/changes")
      end

      it "update the portal for users who dont use v1 with erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/api/v2/changes" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/api/v2/changes")
      end

      it "update the portal for users who use v1 with erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/api/v2/changes" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/api/v2/changes")
      end

      it "update the portal for users who use v1 with erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: "preferences",
                               publish_button: "Save and Publish",
                               portal_template: { header: "fs.com/api/v2/changes" }}
        @account.reload
        expect(@account.main_portal.template.header).to be_eql("fs.com/api/v2/changes")
      end
    end
  end

  it "should update the portal with the customized changes and preview it" do
    color = "##{SecureRandom.hex(3)}"
    updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
    put :update, params: { portal_id: @account.main_portal.id,
                 portal_tab: "preferences",
                 preview_button: "Preview",
                 portal_template: { preferences: updated_preferences }}
    @account.reload
    @account.main_portal.template.get_draft.preferences["bg_color"].should be_eql(color)
    expect(response.body).to match("http://#{@account.full_domain}/support/preview")
    get :clear_preview, params: { portal_id: @account.main_portal.id }
    response.body.should be_eql("success")
  end

  it "should update the child portal with the customized changes and preview it" do
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    color = "##{SecureRandom.hex(3)}"
    child_portal = create_child_portal
    updated_preferences = child_portal.template.default_preferences.merge({bg_color: color})
    allow(User).to receive(:current).and_return(@agent)
    put :update, params: { portal_id: child_portal.id,
                 portal_tab: "preferences",
                 preview_button: "Preview",
                 portal_template: { preferences: updated_preferences }}
    child_portal.template.get_draft.preferences["bg_color"].should be_eql(color)
    expect(response.body).to match("http://#{child_portal.portal_url}/support/preview")
    get :clear_preview, params: { portal_id: child_portal.id }
    destroy_child_portal(child_portal.id)
    response.body.should be_eql("success")
  end

  it "should publish the portal with the customized changes" do
    color = "##{SecureRandom.hex(3)}"
    updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
    put :update, params: { portal_id: @account.main_portal.id,
                 portal_tab: "preferences",
                 portal_template: { preferences: updated_preferences }}
    @account.main_portal.template.preferences[:bg_color].should_not be_eql(color)
    get :publish, params: { portal_id: @account.main_portal.id }
    @account.reload
    @account.main_portal.template.preferences[:bg_color].should be_eql(color)
  end

  it "should reset the portal to last-published" do
    initial_color = @account.main_portal.template.preferences[:bg_color]
    color = "##{SecureRandom.hex(3)}"
    updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
    put :update, params: { portal_id: @account.main_portal.id,
                 portal_tab: "preferences",
                 portal_template: { preferences: updated_preferences }}
    put :soft_reset, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: ["preferences"]}
    @account.main_portal.template.preferences[:bg_color].should be_eql(initial_color)
  end

  it "should reset the portal to default preferences" do
    color = @account.main_portal.template.default_preferences[:bg_color]
    get :restore_default, params: { portal_id: @account.main_portal.id }
    @account.reload
    @account.main_portal.template.preferences[:bg_color].should be_eql(color)
  end

  it "should reset the portal by clearing all redis keys" do
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
    color = @account.main_portal.template.default_preferences[:bg_color]
    get :restore_default, params: { portal_id: @account.main_portal.id }
    @account.reload
    @account.main_portal.template.preferences[:bg_color].should be_eql(color)
  end

  it "should not update the portal when current user is unverified" do
    begin
      make_user_unverified

      color = "##{SecureRandom.hex(3)}"
      updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color})
      put :update, params: { portal_id: @account.main_portal.id,
                   portal_tab: "preferences",
                   portal_template: { preferences: updated_preferences }}
       expect(flash["error"]).to match(I18n.t('flash.general.unverified_user'))
    ensure
      make_user_verified
    end
  end

  describe '#try_it_out' do
    context 'when try_portal_designer_erm is enabled' do
      it 'redirects to main portal portal_designer page' do
        stub_disable_portal_designer_rspec
        stub_try_portal_designer_erm_rspec
        post :try_it_out, params: { portal_id: @account.main_portal.id}
        expect(response).to redirect_to("/a/portals/#{@account.main_portal.id}/customise")
      end

      it 'redirects to child portal portal_designer page' do
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        stub_disable_portal_designer_rspec
        stub_try_portal_designer_erm_rspec
        child_portal = create_child_portal
        post :try_it_out, params: { portal_id: child_portal.id}
        expect(response).to redirect_to("/a/portals/#{child_portal.id}/customise")
      end
    end

    context 'when try_portal_designer_erm is disabled' do
      it 'render restricted agent error message' do
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        stub_disable_portal_designer_rspec
        stub_disable_try_portal_designer_erm_rspec
        @portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
        @portal.save
        post :try_it_out, params: { portal_id: @account.main_portal.id}
        expect(flash[:notice]).to eq(I18n.t('flash.agents.restricted_error_msg'))
      end
    end
  end

  describe '#check_feature' do
    context 'when current plan is lower plan' do
      before do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(false)
      end

      it 'allows to update colors and fonts' do
        color = "##{SecureRandom.hex(3)}"
        updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color, fontWeightSemibold: 10})
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { preferences: updated_preferences }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
      end

      it 'allows to update css' do
        updated_preferences = @account.main_portal.template.default_preferences.merge({custom_css: "custom css"})
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { preferences: updated_preferences }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
      end

      it 'does not allow to update layout' do
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { header: "custom header" }}
        expect(flash[:error]).to match(I18n.t('flash.general.access_denied'))
      end
    end

    context 'when current plan is one of higher plans' do
      before do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(true)
      end

      it 'allows to update colors and fonts' do
        color = "##{SecureRandom.hex(3)}"
        updated_preferences = @account.main_portal.template.default_preferences.merge({bg_color: color, fontWeightSemibold: 10})
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { preferences: updated_preferences }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
      end

      it 'allows to update css' do
        updated_preferences = @account.main_portal.template.default_preferences.merge({custom_css: "custom css"})
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { preferences: updated_preferences }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
      end

      it 'allows to update layout' do
        put :update, params: { portal_id: @account.main_portal.id,
                     portal_tab: "preferences",
                     portal_template: { header: "custom header" }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
      end
    end

    context 'when layout_customization feature is enabled' do
      it 'permits layout fields' do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: 'preferences',
                               publish_button: 'Save and Publish',
                               portal_template: { header: 'custom header' }}
        expect(response.status).to be(200)
        expect(flash[:error]).to be_nil
        @account.reload
        expect(@account.main_portal.template.header).to be_eql('custom header')
      end
    end

    context 'when layout_customization  feature is disabled' do
      it 'does not permit layout fields' do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(true)
        allow_any_instance_of(Admin::TemplatesController).to receive(:check_feature).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: 'preferences',
                               publish_button: 'Save and Publish',
                               portal_template: { header: 'custom header' }}
        @account.reload
        expect(@account.main_portal.template.header).to be_nil
      end
    end

    context 'when css_customization feature is enabled' do
      it 'permits css fields' do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(true)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: 'preferences',
                               publish_button: 'Save and Publish',
                               portal_template: {custom_css: 'body {background-color: var(--layout-container-background);}'}}
        @account.reload
        expect(@account.main_portal.template.custom_css).to be_eql('body {background-color: var(--layout-container-background);}')
      end
    end

    context 'when css_customization feature is disabled' do
      it 'does not permit css fields' do
        allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
        allow_any_instance_of(Account).to receive(:features?).with(:css_customization).and_return(false)
        put :update, params: { portal_id: @account.main_portal.id,
                               portal_tab: 'preferences',
                               publish_button: 'Save and Publish',
                               portal_template: { custom_css: 'custom css' }}
        @account.reload
        expect(@account.main_portal.template.custom_css).to be_nil
      end
    end
  end
end
