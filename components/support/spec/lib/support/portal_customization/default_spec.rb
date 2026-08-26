# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Support::PortalCustomization::Default do
  describe '#translations' do
    it 'returns nil' do
      default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
      expect(default.translations).to be_nil
    end
  end
  context 'when page_type is freshdesk' do
    describe '#head' do
      it 'returns the DEFAULT_SUPPORT_V2_HEAD head' do
        @agent.make_current
        default = Support::PortalCustomization::Default.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(default.head).to eq(Portal::Template::DEFAULT_SUPPORT_V2_HEAD)
      end
    end
    describe '#layout' do
      it 'returns the default versions layout' do
        @agent.make_current
        default = Support::PortalCustomization::Default.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(default.layout).to eq({})
      end
    end

    describe '#customized_pages' do
      it 'returns the default pages' do
        @agent.make_current
        default = Support::PortalCustomization::Default.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        default.customized_pages
      end
    end

    describe '#theme_scoper' do
      it 'returns a new portal template' do
        @agent.make_current
        default = Support::PortalCustomization::Default.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(default.theme_scoper.new_record?).to be true
      end
    end

    describe '#theme_version' do
      it 'returns the default theme version' do
        @agent.make_current
        allow_any_instance_of(Portal).to receive(:preview?).and_return(false)
        default = Support::PortalCustomization::Default.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(default.theme_version).to eq("#{Portal::APP_CACHE_VERSION}0")
      end
    end
  end
  context 'when portal is in preview mode' do
    before(:each) { allow_any_instance_of(Portal).to receive(:preview?).and_return(true) }
    describe '#head' do
      it 'returns the head of the draft' do
        @agent.make_current
        portal_template = @account.reload.main_portal.template
        portal_template.head = "#{portal_template.head}<dummy></dummy>"
        portal_template.draft!
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.head).to match('<dummy></dummy>')
        portal_template.clear_cache!
      end
    end

    describe '#layout' do
      it 'returns the layout of the draft' do
        @agent.make_current
        portal_template = @account.reload.main_portal.template
        portal_template.layout = "#{portal_template.layout}<dummy></dummy>"
        portal_template.draft!
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.layout['page_layout']).to match('<dummy></dummy>')
        portal_template.clear_cache!
      end
    end

    describe '#customized_pages' do
      it 'returns the customized pages of the draft' do
        @agent.make_current
        portal_template = @account.main_portal.template
        portal_template.cache_page(:portal_home, portal_template.pages.new(page_type: Portal::Page.page_key_by_token[:portal_home], content: '<dummy></dummy>'))
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.customized_pages['home']).to match('<dummy></dummy>')
        portal_template.clear_page_cache!(:portal_home)
      end
    end

    describe '#theme_scoper' do
      it 'returns the draft template as the scoper' do
        @agent.make_current
        portal_template = @account.main_portal.template
        portal_template.head = "#{portal_template.head}<dummy></dummy>"
        portal_template.draft!
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.theme_scoper).to eq(portal_template.get_draft)
        portal_template.clear_cache!
      end
    end

    describe '#theme_version' do
      it 'returns the theme_version as the scoper' do
        @agent.make_current
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.theme_version).to match('preview=true')
      end
    end
  end
  context 'when portal is not in preview mode' do
    before(:each) { allow_any_instance_of(Portal).to receive(:preview?).and_return(false) }

    describe '#layout' do
      it "returns the published portal's layout" do
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.layout).to match(@account.main_portal.template.as_blueprint(view: :support).compact)
      end
    end

    describe '#customized_pages' do
      it "returns the published portal's customized_pages" do
        portal_template = @account.main_portal.template
        pages = [portal_template.pages.new(page_type: Portal::Page.page_key_by_token[:portal_home], content: '<dummy></dummy>')]
        expect_any_instance_of(Portal::Template).to receive(:pages).and_return(pages)
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.customized_pages['home']).to eq('<dummy></dummy>')
      end
    end

    describe '#theme_scoper' do
      it "returns the published portal's theme_scoper" do
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.theme_scoper).to eq(@account.main_portal.template)
      end
    end

    describe '#theme_version' do
      it "returns the published portal's theme_version" do
        
      end
      it "returns the published portal's theme_version" do
        default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
        expect(default.theme_version).to eq("#{Portal::APP_CACHE_VERSION}#{@account.main_portal.template.updated_at.to_i}")
      end
    end
  end
  describe '#published_date' do
    it "gives the published portal's updated_date" do
      default = Support::PortalCustomization::Default.new(params: {}, portal: @account.main_portal)
      expect(default.published_date).to eq(@account.main_portal.template.updated_at)
    end
  end
end
