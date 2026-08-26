# frozen_string_literal: true

module PortalVersionsHelpers
  DUMMY_PARAMS = {
    description: 'Default Version - Use this version to Reset to Default',
    title: 'Default',
    content: {
      pages: {
        user_login: '<user_login></user_login>',
        portal_home: '<portal_home></portal_home>',
        ticket_list: '<ticket_list></ticket_list>',
        ticket_view: '<ticket_view></ticket_view>',
        user_signup: '<user_signup></user_signup>',
        article_list: '<article_list></article_list>',
        article_view: '<article_view></article_view>',
        search_layout: '<search_layout></search_layout>',
        search_result: '<search_result></search_result>',
        solution_home: '<solution_home></solution_home>',
        submit_ticket: '<submit_ticket></submit_ticket>',
        announcement_view: '<announcement_view></announcement_view>',
        pending_approvals: '<pending_approvals></pending_approvals>',
        solution_category: '<solution_category></solution_category>',
        announcements_home: '<announcements_home></announcements_home>'
      },
      template: {
        preferences: {
          bg_color: '#ebeff3',
          header_color: '#ffffff',
          footer_color: '#ffffff',
          baseFont: 'Roboto',
          textColor: '#12344d',
          headingsFont: 'Roboto',
          headingsColor: '#12344d',
          secondaryFont: 'Roboto',
          secondaryColor: '#475867',
          linkColor: '#2C5CC5',
          linkColorHover: '#283da5',
          nav_background: '#ffffff',
          nav_active: '#2C5CC5',
          nav_hover: '#ebeff3',
          nonResponsive: 'false',
          fontWeightSemibold: '600',
          fontWeightBold: '700',
          headingsWeightSemibold: '600',
          headingsWeightBold: '700',
          secondaryWeightSemibold: '600',
          secondaryWeightBold: '700'
        },
        custom_css: '',
        header: '<header-test></header-test>',
        footer: 'footer',
        layout: 'layout',
        head: 'head'
      },
      translations: {
        test: 'test'
      }
    }
  }

  def api_expected_keys
    @_api_expected_keys ||= %w(msp_enabled id portal_id updated_at description title content published_by draft portal modified_pages support_v1 try_portal_designer_erm)
  end

  def current_draft
    @account.main_portal.reload.versions.new.draft
  end

  def create_draft_with_dummy_params(admin)
    admin.make_current
    @account.main_portal.versions.new(PortalVersionsHelpers::DUMMY_PARAMS).draft!
  end

  def create_new_version(admin)
    admin.make_current
    version = Portal::Version.default_version(@account.main_portal)
    version.save
    version.reload
  end

  def create_customized_version_in_portal(admin, portal)
    admin.make_current
    version = portal.versions.new(PortalVersionsHelpers::DUMMY_PARAMS)
    version.save
    version.publish!
    version.reload
  end

  def create_draft(admin)
    admin.make_current
    version = Portal::Version.default_version(@account.main_portal)
    version.draft!
    version
  end

  def discard_draft(admin)
    admin.make_current
    @account.main_portal.versions.new.discard_draft
  end

  def stub_feature
    stub_account_feature
    stub_portal_feature
  end

  def stub_portal_designer_feature_rspec
    stub_account_feature_rspec
    stub_portal_feature_rspec
  end

  def stub_try_it_out
    Portal.any_instance.stubs(:try_it_out?).returns(true)
  end

  def stub_try_it_out_rspec
    allow_any_instance_of(Portal).to receive(:try_it_out?).and_return(true)
  end

  def unstub_try_it_out
    Portal.any_instance.unstub(:try_it_out?)
  end

  def stub_support_v2
    Account.any_instance.stubs(:support_v2?).returns(true)
  end

  def stub_support_v2_rspec
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  def unstub_support_v2
    Account.any_instance.unstub(:support_v2?)
  end

  def stub_disable_support_v2
    Account.any_instance.stubs(:support_v2?).returns(false)
  end

  def stub_disable_support_v2_rspec
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
  end

  def stub_account_feature
    Account.any_instance.stubs(:portal_designer?).returns(true)
  end

  def stub_account_feature_rspec
    allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
  end

  def stub_portal_feature
    Portal.any_instance.stubs(:portal_designer?).returns(true)
  end

  def stub_portal_feature_rspec
    allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
  end

  def unstub_account_feature
    Account.any_instance.unstub(:portal_designer?)
  end

  def unstub_portal_feature
    Portal.any_instance.unstub(:portal_designer?)
  end

  def unstub_feature
    unstub_account_feature
    unstub_portal_feature
  end

  def stub_disable_feature
    Account.any_instance.stubs(:portal_designer?).returns(false)
    Portal.any_instance.stubs(:portal_designer?).returns(false)
  end

  def stub_disable_portal_designer_rspec
    allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
    allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
  end

  def stub_try_portal_designer_erm
    Account.any_instance.stubs(:try_portal_designer_erm?).returns(true)
  end

  def stub_try_portal_designer_erm_rspec
    allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
  end

  def unstub_try_portal_designer_erm
    Account.any_instance.unstub(:try_portal_designer_erm?)
  end

  def stub_disable_try_portal_designer_erm
    Account.any_instance.stubs(:try_portal_designer_erm?).returns(false)
  end

  def stub_disable_try_portal_designer_erm_rspec
    allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
  end

  def create_child_portal
    allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
    allow_any_instance_of(Portal).to receive(:cert_request_needed?).and_return(false)
    stub_user = Account.current.users.first || Account.current.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    Account.current.features.msp_plugin.create
    Account.current.enable_skip_portal_cname_chk!
    portal = Portal.new({name: "#{Faker::Lorem.characters(number: 25)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name + ".com"}"})
    portal.save!
    portal.reload
  end

  def destroy_child_portal(portal_id)
    Account.current.portals.find_by(id: portal_id).destroy
    Account.current.clear_skip_portal_cname_chk!
    Account.current.features.msp_plugin.destroy
  end

  def admin
    @_admin ||= add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
  end

  def create_portal_with_customized_version(agent)
    portal = create_child_portal
    create_customized_version_in_portal(agent, portal)
    portal.reload
  end

  def extract_files_from_zip(zip_content)
    files = {}
    Zip::InputStream.open(StringIO.new(zip_content)) do |zip|
      while (entry = zip.get_next_entry)
        files[entry.name] = zip.read
      end
    end
    files
  end

  def legacy_customized_content(portal, version)
    customized_pages = portal.template.pages.map { |page| [Portal::Page.page_token_by_key[page.page_type], page.content] }.to_h
    customized_layout = default_template(version).keys.index_with do |key|
                          portal.template.send(key)
                        end.compact

    content = default_template(version).merge(customized_layout)
    content = content.merge(default_pages(version).merge(customized_pages))
    content
  end

  def default_template(version)
    {
      preferences: Portal::Template::DEFAULT_PREFERENCES[version],
      custom_css: ''
    }.merge(PortalCustomization::LegacyContentDownload::DEFAULT_LAYOUT[version].transform_values { |filepath| File.read(filepath) })
  end

  def default_pages(version)
    PortalCustomization::LegacyContentDownload::DEFAULT_PAGES[version].transform_values { |filepath| File.read(filepath) }
  end

  def versioned_customized_content(portal)
    customized_version = portal.versions.find(portal.version_id).content
    version = Portal::Version::DEFAULT_VERSION[:content].deep_merge(customized_version).with_indifferent_access
    version = processed_version_content(version)
    version
  end

  def processed_version_content(version)
    version.each_with_object({}) do |(key, value), new_hash|
      case key
      when 'pages', 'template'
        new_hash.merge!(value)
      else
        new_hash[key] = value
      end
    end
  end
end
