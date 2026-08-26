# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::PreviewRedirect do
  include SolutionsHelper
  include Itil::AnnouncementHelper
  include TicketHelper
  STATIC_PAGE_EXPECTATIONS = {
    portal_home: "/support/home?preview=true",
    user_signup: "/support/signup?preview=true",
    user_login: "/support/login?preview=true",
    profile_edit: "/support/profile/edit?preview=true",
    search: "/support/search?preview=true",
    solution_home: "/support/solutions?preview=true",
    solution_category: "/support/solutions?preview=true",
    announcements_home: "/support/announcements?preview=true",
    pending_approvals: "/support/approvals/pending?preview=true",
    catalog_items: "/support/catalog/items?preview=true",
    catalog_item: "/support/home?preview=true",
    purchase_order: "/support/home?preview=true",
    submit_ticket: "/support/tickets/new?preview=true",
    ticket_list: "/support/tickets?preview=true",
    password_reset: "/support/home?preview=true",
    activation_form: "/support/home?preview=true",
    employee_onboarding: "/support/employee_onboarding?preview=true",
    employee_onboarding_new: "/support/employee_onboarding/new?preview=true",
    employee_onboarding_view: "/support/home?preview=true",
    employee_onboarding_tkt_view: "/support/home?preview=true",
    offboarding: "/support/employee_offboarding?preview=true",
    offboarding_view: "/support/home?preview=true",
    offboarding_new: "/support/employee_offboarding/new?preview=true",
    offboarding_view: "/support/home?preview=true",
    offboarding_tkt_view: "/support/home?preview=true",
    change_list: "/support/changes?preview=true",
    change_view: "/support/home?preview=true",
    change_create: "/support/changes/new?preview=true",
    search_layout: "/support/search?preview=true",
    search_result: "/support/search?preview=true"
  }
  SHOW_PAGES = [:article_list, :article_view, :announcement_view, :ticket_view]
  V1_STATIC_PAGES = Portal::Page::PAGE_REDIRECT_ACTION_BY_TOKEN[:v1].keys - SHOW_PAGES
  V2_STATIC_PAGES = Portal::Page::PAGE_REDIRECT_ACTION_BY_TOKEN[:v2].keys - SHOW_PAGES

  describe '#call' do
    context 'when portal version is v1' do
      before do
        allow(Portal::Page).to receive(:version).and_return(:v1)
      end
      context 'when the page_label is a static page' do
        V1_STATIC_PAGES.each do |page_label|
          context "when page_label is  #{page_label}" do
            it "responds with #{STATIC_PAGE_EXPECTATIONS[page_label]}" do
              expect(Portal::PreviewRedirect.new(page_label: page_label).call).to eq(STATIC_PAGE_EXPECTATIONS[page_label])
            end
          end
        end
      end
      context 'when the page_label is a show page' do
        context 'when the page_label is article_list' do
          it 'returns the folder view path' do
            category = create_category( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
            create_folder( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
             category_id: category.id } )
            expect(Portal::PreviewRedirect.new(page_label: :article_list).call).to match(%r{/support/solutions/folders/[0-9]*\?preview=true})
          end
        end
        context 'when the page_label is article_view' do
          it 'returns the article view path' do
            quick_create_article
            expect(Portal::PreviewRedirect.new(page_label: :article_view).call).to match(%r{/support/solutions/articles/[0-9]*\?preview=true})
          end
        end
        context 'when the page_label is announcement_view' do
          it 'returns the folder view path' do
            generate_announcements(1, 1)
            expect(Portal::PreviewRedirect.new(page_label: :announcement_view).call).to match(%r{/support/announcements/[0-9]*\?preview=true})
          end
        end
        context 'when the page_label is ticket_view' do
          it 'returns the folder view path' do
            user = create_dummy_customer.make_current
            create_ticket(requester_id: user.id)
            expect(Portal::PreviewRedirect.new(page_label: :ticket_view).call).to match(%r{/support/tickets/[0-9]*\?preview=true})
          end
        end
      end
    end
    context 'when portal version is v2' do
      before do
        allow(Portal::Page).to receive(:version).and_return(:v2)
      end
      context 'when the page_label is a static page' do
        V2_STATIC_PAGES.each do |page_label|
          context "when page_label is  #{page_label}" do
            it "responds with #{STATIC_PAGE_EXPECTATIONS[page_label]}" do
              expect(Portal::PreviewRedirect.new(page_label: page_label).call).to eq(STATIC_PAGE_EXPECTATIONS[page_label])
            end
          end
        end
      end
      context 'when the page_label is a show page' do
        context 'when the page_label is article_list' do
          it 'returns the folder view path' do
            category = create_category( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
            create_folder( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
             category_id: category.id } )
            expect(Portal::PreviewRedirect.new(page_label: :article_list).call).to match(%r{/support/solutions/folders/[0-9]*\?preview=true})
          end
        end
        context 'when the page_label is article_view' do
          it 'returns the article view path' do
            quick_create_article
            expect(Portal::PreviewRedirect.new(page_label: :article_view).call).to match(%r{/support/solutions/articles/[0-9]*\?preview=true})
          end
          context 'when article is not created' do
            it 'returns the support home path' do
              allow_any_instance_of(Portal::PreviewRedirect).to receive(:page_model_action).and_return('dummy')
              expect(Portal::PreviewRedirect.new(page_label: :article_view).call).to match(STATIC_PAGE_EXPECTATIONS[:portal_home])
            end
          end
        end
        context 'when the page_label is announcement_view' do
          it 'returns the folder view path' do
            generate_announcements(1, 1)
            expect(Portal::PreviewRedirect.new(page_label: :announcement_view).call).to match(%r{/support/announcements/[0-9]*\?preview=true})
          end
        end
        context 'when the page_label is ticket_view' do
          it 'returns the folder view path' do
            user = create_dummy_customer.make_current
            create_ticket(requester_id: user.id)
            expect(Portal::PreviewRedirect.new(page_label: :ticket_view).call).to match(%r{/support/tickets/[0-9]*\?preview=true})
          end
          context 'when ticket is not created' do
            it 'returns the support home path' do
              allow_any_instance_of(Portal::PreviewRedirect).to receive(:page_model_action).and_return('dummy')
              expect(Portal::PreviewRedirect.new(page_label: :ticket_view).call).to match(STATIC_PAGE_EXPECTATIONS[:portal_home])
            end
          end
        end
      end
    end
  end
end
