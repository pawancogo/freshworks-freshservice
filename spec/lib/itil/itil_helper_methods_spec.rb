# frozen_string_literal: false
require 'spec_helper'
RSpec.describe Itil::ItilHelperMethods, type: :helper do
  setup :activate_authlogic

  context 'itil_pagination_html' do
    it 'should encode search term in next page URL' do
      options = { current_page: 1, per_page: 30, total_pages: 5, search_term: 'Test & Ticket', previous_label: 'Previous', next_label: 'Next' }
      allow_any_instance_of(RSpec::ExampleGroups::ItilItilHelperMethods::ItilPaginationHtml).to receive(:shortcut).and_return('test_shortcut')
      result = itil_pagination_html('/search/tickets', options, false)
      expect(result).to include("href='/search/tickets?page=2&term=Test+%26+Ticket' class='next_page'")
    end

    it 'should encode search term in next and previous page URL' do
      options = { current_page: 2, per_page: 30, total_pages: 5, search_term: 'Test & Ticket', previous_label: 'Previous', next_label: 'Next' }
      allow_any_instance_of(RSpec::ExampleGroups::ItilItilHelperMethods::ItilPaginationHtml).to receive(:shortcut).and_return('test_shortcut')
      result = itil_pagination_html('/search/tickets', options, false)
      expect(result).to include("href='/search/tickets?page=3&term=Test+%26+Ticket' class='next_page'")
      expect(result).to include("class='prev_page' href='/search/tickets?page=1&term=Test+%26+Ticket'")
    end

    it 'should encode search term when it is html escaped' do
      options = { current_page: 2, per_page: 30, total_pages: 5, search_term: 'Test &amp; Ticket', previous_label: 'Previous', next_label: 'Next' }
      allow_any_instance_of(RSpec::ExampleGroups::ItilItilHelperMethods::ItilPaginationHtml).to receive(:shortcut).and_return('test_shortcut')
      result = itil_pagination_html('/search/tickets', options, false)
      expect(result).to include("href='/search/tickets?page=3&term=Test+%26+Ticket' class='next_page'")
      expect(result).to include("class='prev_page' href='/search/tickets?page=1&term=Test+%26+Ticket'")
    end
  end
end
