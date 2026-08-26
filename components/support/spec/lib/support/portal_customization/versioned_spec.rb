# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::PortalCustomization::Versioned do
  include PortalVersionsHelpers
  context 'when page_type is freshdesk' do
    describe '#head' do
      it 'returns the DEFAULT_SUPPORT_V2_HEAD head' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.head).to eq(Portal::Template::DEFAULT_SUPPORT_V2_HEAD)
      end
    end
    describe '#layout' do
      it 'returns the versioned versions layout' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.layout).to eq(Portal::Version.default_version(@account.main_portal).as_blueprint(view: :layout).compact)
      end
    end

    describe '#customized_pages' do
      it 'returns the versioned pages' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.customized_pages.keys).to eq(%w(home signup login search search_results solutions_home solutions_folder_list articles_list article_view announcements_list announcement_detail approval_list ticket_new ticket_list ticket_show))
      end
    end

    describe '#theme_scoper' do
      it 'returns a new portal template' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.theme_scoper.new_record?).to be true
      end
    end

    describe '#theme_version' do
      it 'returns the versioned theme version' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.theme_version).to match("#{Portal::APP_CACHE_VERSION}")
      end
    end

    describe '#translations' do
      it 'returns nil' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {page_type: 'freshdesk'}, portal: @account.main_portal)
        expect(versioned.translations).to eq(nil)
      end
    end
  end

  context 'when portal is in preview mode' do
    before(:each) do
      allow_any_instance_of(Portal).to receive(:preview?).and_return(true)
      @agent.make_current
      create_draft_with_dummy_params(@agent)
    end
    after(:each) do
      discard_draft(@agent.make_current)
    end
    describe '#head' do
      it 'returns the draft head' do
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.head).to eq('head')
      end
    end
    describe '#layout' do
      it 'returns the draft layout' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.layout).to eq("header" => "<header-test></header-test>", "footer" => "footer", "page_layout" => "layout")
      end

      context "when optimized custom page flag is enabled" do
        it 'return the only published layout' do
          allow(BaseRedis).to receive(:key_exists?).and_return(true)
          @agent.make_current
          new_version = @account.main_portal.versions.new({
            description: 'Default Version - Use this version to Reset to Default',
            title: 'Default',
            content: {
            template: {
              layout: '<layout></layout>'
            }
          }});
          new_version.publish!
          main_portal = @account.main_portal
          main_portal.version_id = new_version.id
          main_portal.save
          allow_any_instance_of(Portal).to receive(:current_version).and_return(new_version)
          versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: main_portal)
          expect(versioned.layout.keys).to match_array(%w(page_layout))
        end
      end

      context "when optimized custom page flag is not enabled" do
        it 'return the default and published layout' do
          allow(BaseRedis).to receive(:key_exists?).and_return(false)
          @agent.make_current
          new_version = @account.main_portal.versions.new({
            description: 'Default Version - Use this version to Reset to Default',
            title: 'Default',
            content: {
            template: {
              layout: '<layout></layout>'
            }
          }});
          new_version.publish!
          main_portal = @account.main_portal
          main_portal.version_id = new_version.id
          main_portal.save
          allow_any_instance_of(Portal).to receive(:current_version).and_return(new_version)
          versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: main_portal)
          expect(versioned.layout.keys).not_to match_array(%w(page_layout))
        end
      end
    end

    describe '#customized_pages' do
      it 'returns the draft pages' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.customized_pages).to eq(
          {
            login: "<user_login></user_login>",
            home: "<portal_home></portal_home>",
            ticket_list: "<ticket_list></ticket_list>",
            ticket_show: "<ticket_view></ticket_view>",
            signup: "<user_signup></user_signup>",
            articles_list: "<article_list></article_list>",
            article_view: "<article_view></article_view>",
            search: "<search_layout></search_layout>",
            search_results: "<search_result></search_result>",
            solutions_home: "<solution_home></solution_home>",
            ticket_new: "<submit_ticket></submit_ticket>",
            announcement_detail: "<announcement_view></announcement_view>",
            approval_list: "<pending_approvals></pending_approvals>",
            solutions_folder_list: "<solution_category></solution_category>",
            announcements_list: "<announcements_home></announcements_home>"
          }.stringify_keys
        )
      end

      context "when optimized custom page flag is enabled" do
        it 'return the only published layout' do
          allow(BaseRedis).to receive(:key_exists?).and_return(true)
          @agent.make_current
          new_version = @account.main_portal.versions.new({
            description: 'Default Version - Use this version to Reset to Default',
            title: 'Default',
            content: {
            pages: {
              ticket_list: '<ticket_list></ticket_list>'
            }
          }});
          new_version.publish!
          main_portal = @account.main_portal
          main_portal.version_id = new_version.id
          main_portal.save
          allow_any_instance_of(Portal).to receive(:current_version).and_return(new_version)
          versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: main_portal)
          expect(versioned.customized_pages.keys).to match_array(%w(ticket_list))
        end
      end

      context "when optimized custom page flag is not enabled" do
        it 'return the default and published pages' do
          allow(BaseRedis).to receive(:key_exists?).and_return(false)
          @agent.make_current
          new_version = @account.main_portal.versions.new({
            description: 'Default Version - Use this version to Reset to Default',
            title: 'Default',
            content: {
            pages: {
              ticket_list: '<ticket_list></ticket_list>'
            }
          }});
          new_version.publish!
          main_portal = @account.main_portal
          main_portal.version_id = new_version.id
          main_portal.save
          allow_any_instance_of(Portal).to receive(:current_version).and_return(new_version)
          versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: main_portal)
          expect(versioned.customized_pages.keys).not_to match_array(%w(ticket_list))
        end
      end
    end

    describe '#theme_scoper' do
      it 'returns the draft' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.theme_scoper.new_record?).to be true
        expect(versioned.theme_scoper.updated_at).to eq(current_draft.updated_at)
      end
    end

    describe '#theme_version' do
      it 'returns the versioned theme version' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.theme_version).to match("#{Portal::APP_CACHE_VERSION}#{current_draft.updated_at.to_i}")
      end
    end

    describe '#translations' do
      it 'returns nil' do
        @agent.make_current
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.translations).to eq("test" => 'test')
      end
    end
  end

  context 'when portal is not in preview mode' do
    before(:each) do
      allow_any_instance_of(Portal).to receive(:preview?).and_return(false)
      @agent.make_current

    end
    context 'when published version is present' do
      it "calls the current published version" do
        create_draft_with_dummy_params(@agent)
        current_draft.publish!
        expect(@account.main_portal).to receive(:current_version)
        Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal).theme_scoper
      end
    end

    context 'when published version is not present' do
      it "calls default version" do
        # stub
        allow(@account.main_portal).to receive(:current_version).and_return(nil)
        # stub
        expect(Portal::Version).to receive(:default_version).with(@account.main_portal)
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        versioned.theme_scoper
      end
      it "loads the default version" do
        # stub
        allow(@account.main_portal).to receive(:current_version).and_return(nil)
        # stub
        versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
        expect(versioned.theme_scoper.new_record?).to eq true
      end
    end
  end

  context 'when current page is a designer page' do
    [:builder, :fonts].each do |page_type|
      context "when #{page_type} param is true" do
        it 'sets portal in preview mode' do
          @agent.make_current
          allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
          @account.main_portal.clear_preview!
          versioned = Support::PortalCustomization::Versioned.new(params: {page_type: true, designer: true}, portal: @account.main_portal)
          versioned.current_version
          expect(@account.main_portal.preview?).to eq("true")
        end
      end
    end
  end
  describe '#published_date' do
    it "gives the published version's updated_date" do
      version = create_new_version(@agent)
      version.publish!
      versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal.reload)
      expect(versioned.published_date).to eq(version.reload.updated_at)
    end

    it "gives nil when portal has no versions created" do
      allow_any_instance_of(Portal).to receive(:current_version).and_return(nil)
      versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
      expect(versioned.published_date).to eq(nil)
    end
  end

  describe '#published_by' do
    it "gives the user who published the portal" do
      version = create_new_version(@agent)
      version.publish!
      versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal.reload)
      expect(versioned.published_by.id).to eq(version.reload.published_by.id)
    end

    it "gives nil when portal has no versions created" do
      allow_any_instance_of(Portal).to receive(:current_version).and_return(nil)
      versioned = Support::PortalCustomization::Versioned.new(params: {}, portal: @account.main_portal)
      expect(versioned.published_by).to eq(nil)
    end
  end
end
