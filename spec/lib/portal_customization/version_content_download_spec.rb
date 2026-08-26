# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PortalCustomization::VersionContentDownload do
  include PortalVersionsHelpers

  describe '#call' do
    it 'download the customization content in zip' do
      portal = create_portal_with_customized_version(admin)
      expected_versioned_files = ['user_login.txt', 'portal_home.txt', 'ticket_list.txt', 'ticket_view.txt', 'user_signup.txt', 'article_list.txt', 'article_view.txt', 'search_layout.txt',
                                    'search_result.txt', 'solution_home.txt', 'submit_ticket.txt', 'announcement_view.txt', 'pending_approvals.txt', 'solution_category.txt', 'announcements_home.txt',
                                    'preferences.txt', 'custom_css.txt', 'header.txt', 'footer.txt', 'layout.txt', 'head.txt', 'translations.txt']
      content_downloader = described_class.new(portal: portal)
      zip_response = extract_files_from_zip(content_downloader.call)
      expect(zip_response.keys.count).to be_eql(expected_versioned_files.count)
      expect(zip_response.keys).to eq(expected_versioned_files)
    end

    context 'when portal version customization has unknown symbal content' do
      it 'not includes the unknown symbal in content zip' do
        allow_any_instance_of(PortalCustomization::VersionContentDownload).to(receive(:customized_portal_version).and_return({unknown_key: 'unknown_key'}))
        content_downloader = described_class.new(portal: Account.current.main_portal_from_cache)
        content_downloader.call
        expect(content_downloader).not_to receive(:add_nested_files_in_zip)
      end
    end
  end
end
