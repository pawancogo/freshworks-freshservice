# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PortalCustomization::LegacyContentDownload do
  include PortalVersionsHelpers

  describe '#call' do
    context 'when portal version is v1' do
      it 'download the v1 customization content in zip' do
        allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(false)
        v1_expected_template_files = ['portal_home.txt', 'user_signup.txt', 'search.txt', 'solution_home.txt', 'solution_category.txt', 'article_list.txt', 'article_view.txt',
                                      'announcements_home.txt', 'announcement_view.txt', 'pending_approvals.txt', 'submit_ticket.txt', 'ticket_list.txt', 'ticket_view.txt', 'preferences.txt',
                                      'custom_css.txt', 'header.txt', 'footer.txt', 'layout.txt', 'head.txt']
        content_downloader = described_class.new(portal: Account.current.main_portal_from_cache)
        zip_response = extract_files_from_zip(content_downloader.call)
        expect(zip_response.keys.count).to be_eql(v1_expected_template_files.count)
        expect(zip_response.keys).to eq(v1_expected_template_files)
      end
    end

    context 'when portal version is v2' do
      it 'download the v2 customization content in zip' do
        allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(true)
        v2_expected_template_files = ['portal_home.txt', 'user_signup.txt', 'user_login.txt', 'search_layout.txt', 'search_result.txt', 'solution_home.txt', 'solution_category.txt',
                                      'article_list.txt', 'article_view.txt', 'announcements_home.txt', 'announcement_view.txt', 'pending_approvals.txt', 'submit_ticket.txt', 'ticket_list.txt',
                                      'ticket_view.txt', 'preferences.txt', 'custom_css.txt', 'header.txt', 'footer.txt', 'layout.txt', 'head.txt']
        content_downloader = described_class.new(portal: Account.current.main_portal_from_cache)
        zip_response = extract_files_from_zip(content_downloader.call)
        expect(zip_response.keys.count).to be_eql(v2_expected_template_files.count)
        expect(zip_response.keys).to eq(v2_expected_template_files)
      end
    end
  end
end
