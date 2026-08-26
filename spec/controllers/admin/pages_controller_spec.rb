require 'spec_helper'

describe Admin::PagesController do
  setup :activate_authlogic

  def page_label(page_type)
    Portal::Page::PAGE_TYPE_TOKEN_BY_KEY[:v1][page_type]
  end

  def content(page_type)
    page = @account.main_portal.template.pages.new( page_type: page_type )
    File.read("#{Support::Engine.root}/app/views/#{page.default_page}").gsub("h2", "h3")
  end

  before(:each) do
    login_admin
  end

  context 'when account is in v2' do
    it 'should load the page and update the specified portal page' do
      allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(true)
      page_type_number = 600
      page_type = Portal::Page::PAGE_TYPE_TOKEN_BY_KEY[:v2][page_type_number]
      content = File.read(Portal::Page::PAGE_FILE_BY_TOKEN[:v2][page_type]).gsub("h2", "h3")
      put :update, params: { portal_page: { page_type: page_type_number,
                                    content: content },
                    portal_id: @account.main_portal.id,
                    id: page_type_number }
      cached_page = @account.main_portal.template.page_from_cache(Portal::Page::PAGE_TYPE_TOKEN_BY_KEY[:v2][page_type_number])
      expect(cached_page).to be_an_instance_of(Portal::Page)
      expect(cached_page.content).to eq(content)
    end
  end

  it "should update the specified portal page" do
    page_type = 14
    put :update, params: { portal_page: { page_type: page_type,
                                   content: content(page_type) },
                  portal_id: @account.main_portal.id,
                  id: page_type }
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_an_instance_of(Portal::Page)
    cached_page.content.should be_eql(content(page_type))
  end

  it "should update the specified portal page" do
    restricted_page_type = Portal::Page::PAGE_TYPE_KEY_BY_TOKEN[:v1][:profile_edit]
    put :update, params: { portal_page: { page_type: restricted_page_type,
                                   content: content(restricted_page_type) },
                  portal_id: @account.main_portal.id,
                  id: restricted_page_type }
    response.should redirect_to("http://#{@account.full_domain}/support/login")
  end

  it "should update and publish the specified portal page" do
    page_type = 6
    put :update, params: { portal_page: { page_type: page_type,
                                   content: content(page_type) },
                  publish_button: "Save and Publish",
                  portal_id: @account.main_portal.id,
                  id: page_type}
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_nil
    @account.reload
    @account.portal_pages.find_by(page_type: page_type).content.should be_eql(content(page_type))
  end

  describe 'API V1 deprecation' do
    context 'when content contains v1 api' do
      it "update the portal page and preview it for users who dont use v1" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        put :update, params: { portal_page: { page_type: page_type, content: "fs.com/itil/problems.json" },
                               preview_button: "Preview",
                               portal_id: @account.main_portal.id,
                               id: page_type }
        cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
        expect(cached_page).to be_an_instance_of(Portal::Page)
        expect(cached_page.content).to be_eql("fs.com/itil/problems.json")
      end

      it "do not update the portal page for users who dont use v1 when erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        text = "<!-- no url\n-->\n<!-- \nfs.com/itil/problems.json \n-->\nfs.com/itil/problems.json\n<body></body>"
        put :update, params: { portal_page: { page_type: page_type,
                                              content: text },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type)).to be_nil
      end

      it "update the portal page for users who dont use v1 when erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        text = "<!-- no url\n-->\n<!-- \nfs.com/itil/problems.json \n-->\nfs.com/itil/problems.json\n<body></body>"
        put :update, params: { portal_page: { page_type: page_type,
                                              content: text },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql(text)
      end

      it "update the portal page for users who use v1 when erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        put :update, params: { portal_page: { page_type: page_type, content: "fs.com/itil/changes.json" },
                               publish_button: "Save and Publish",
                               proceed_with_api_v1: true,
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql("fs.com/itil/changes.json")
      end

      it "update the portal page for users who use v1 when erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        put :update, params: { portal_page: { page_type: page_type, content: "fs.com/itil/changes.json" },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql("fs.com/itil/changes.json")
      end
    end

    context 'when content does not contains v1 api' do
      it "update the portal page for users who dont use v1 when erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        text = "<!-- no url\n-->\n<!-- \nfs.com/api/v2/problems \n-->\nfs.com/api/v2/problems\n<body></body>"
        put :update, params: { portal_page: { page_type: page_type,
                                              content: text },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql(text)
      end

      it "update the portal page for users who dont use v1 when erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        text = "<!-- no url\n-->\n<!-- \nfs.com/api/v2/problems \n-->\nfs.com/api/v2/problems\n<body></body>"
        put :update, params: { portal_page: { page_type: page_type,
                                              content: text },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql(text)
      end

      it "update the portal page for users who use v1 when erm enable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        put :update, params: { portal_page: { page_type: page_type, content: "fs.com/api/v2/changes" },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql("fs.com/api/v2/changes")
      end

      it "update the portal page for users who use v1 when erm disable" do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        page_type = Portal::Page::PAGE_TYPES[:v1][5][1]
        @account.main_portal.template.pages.new( page_type: page_type )
        put :update, params: { portal_page: { page_type: page_type, content: "fs.com/api/v2/changes" },
                               publish_button: "Save and Publish",
                               portal_id: @account.main_portal.id,
                               id: page_type}
        @account.reload
        expect(@account.portal_pages.find_by(page_type: page_type).content).to be_eql("fs.com/api/v2/changes")
      end
    end
  end

  it "should update and preview the specified portal page" do
    page_type = 13
    put :update, params: { portal_page: { page_type: page_type,
                                   content: content(page_type) },
                  preview_button: "Preview",
                  portal_id: @account.main_portal.id,
                  id: page_type }
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_an_instance_of(Portal::Page)
    cached_page.content.should be_eql(content(page_type))
    response.should redirect_to("http://#{@account.full_domain}/support/preview")
  end

  it "should update and preview the specified portal page with no controller" do
    page_type = 3
    put :update, params: { portal_page: { page_type: page_type,
                                    content: content(page_type)},
                  preview_button: "Preview",
                  portal_id: @account.main_portal.id,
                  id: page_type}
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_an_instance_of(Portal::Page)
    cached_page.content.should be_eql(content(page_type))
    response.should redirect_to("http://#{@account.full_domain}/support/preview")
  end

  it "should soft-reset a page" do
    page_type = 2
    put :update, params: { portal_page: { page_type: page_type,
                                   content: content(page_type) },
                  publish_button: "Save and Publish",
                  portal_id: @account.main_portal.id,
                  id: page_type }
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_nil
    @account.reload
    @account.portal_pages.find_by(page_type: page_type).content.should be_eql(content(page_type))

    new_content = (content(page_type) << Faker::Lorem.characters(number: 10))
    put :update, params: { portal_page: { page_type: page_type,
                                   content: new_content },
                  portal_id: @account.main_portal.id,
                  id: page_type }
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_an_instance_of(Portal::Page)
    cached_page.content.should be_eql(new_content)

    put :soft_reset, params: { page_id: page_type,
                      page_type: page_type,
                      portal_id: @account.main_portal.id,
                      id: page_type }
    cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
    cached_page.should be_nil
  end

  it "should not update the portal page with script" do
    page_type = 1
    put :update, params: { portal_page: { content: "<script>alert();</script>",
                                page_type: page_type },
                 portal_id: @account.main_portal.id,
                 id: page_type }
    expect(flash["error"]).to match(I18n.t('flash.portal.update.restrict_spam'))
  end

  it "should not update portal page for unverified user" do
    begin
      make_user_unverified
      page_type = 1
      put :update, params: { portal_page: { page_type: page_type,
                                     content: content(page_type) },
                    publish_button: "Save and Publish",
                    portal_id: @account.main_portal.id,
                    id: page_type }
      expect(flash["error"]).to match(I18n.t('flash.general.unverified_user'))
    ensure
      make_user_verified
    end
  end

  context 'when account has lower plan and layout_customization feature is not present' do
    it 'returns access denied' do
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
      page_type = 1
      put :update, params: { portal_page: { page_type: page_type,
                                      content: content(page_type) },
                    publish_button: "Save and Publish",
                    portal_id: @account.main_portal.id,
                    id: page_type }
      expect(flash[:error]).to match(I18n.t('flash.general.access_denied'))
    end
  end

  context 'when account has higher plan and layout_customization feature is present' do
    it 'updates portal page' do
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
      page_type = 1
      put :update, params: { portal_page: { page_type: page_type,
                                    content: content(page_type) },
                    portal_id: @account.main_portal.id,
                    id: page_type }
      cached_page = @account.main_portal.template.page_from_cache(page_label(page_type))
      cached_page.should be_an_instance_of(Portal::Page)
      cached_page.content.should be_eql(content(page_type))
    end
  end
end
