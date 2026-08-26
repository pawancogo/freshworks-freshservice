# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Portal::PortalFilters, type: :helper do
  let(:ticket) { double('Ticket') }
  let(:requester) do
    double(
      'Requester',
      name: @user.name).tap do |requester_double|
        allow(requester_double).to receive(:[]).with('name').and_return(@user.name)
      end
  end
  let(:paginate) { { 'parts' => [], 'previous' => nil, 'next' => nil, 'current_page' => 1 } }
  let(:account) { double('Account') }

  before do
    @user = @account.users.first
    allow(helper).to receive(:current_user).and_return(@user)
  end

  describe '#bold' do
    it 'wraps content in a <strong> tag' do
      expect(helper.bold('Hello')).to eq('<strong>Hello</strong>')
    end
  end

  describe '#default_info' do
    context 'when the ticket has a requester and the current user is not the requester' do
      it 'returns the correct ticket info with the requester name and created date' do
        allow(ticket).to receive(:requester).and_return(double('User', name: @user.name))
        allow(ticket).to receive(:created_on).and_return(Time.zone.today.to_s)
        allow(ticket).to receive(:agent).and_return(nil)
        allow(I18n).to receive(:t).with('ticket.portal_created_on', username: ERB::Util.html_escape(@user.name), date: Time.zone.today.to_s).and_return("Created by #{@user.name} on today")

        result = helper.default_info(ticket)
        expect(result).to include("Created by #{@user.name} on today")
      end
    end

    context 'when the ticket requester nil' do
      it 'returns the correct ticket info with same user message' do
        allow(ticket).to receive(:requester).and_return(nil)
        allow(ticket).to receive(:created_on).and_return(Time.zone.today.to_s)
        allow(ticket).to receive(:agent).and_return(nil)
        allow(I18n).to receive(:t).with('ticket.portal_created_on_same_user', date: Time.zone.today.to_s).and_return("Created by #{@user.name} on today")

        result = helper.default_info(ticket)
        expect(result).to include("Created by #{@user.name} on today")
      end
    end

    context 'when the ticket has an agent' do
      it 'includes the assigned agent in the output' do
        allow(ticket).to receive(:agent).and_return(@user)
        allow(ticket).to receive(:requester).and_return(@user)
        allow(ticket).to receive(:created_on).and_return(Time.zone.today.to_s)

        result = helper.default_info(ticket)
        expect(result).to include(@user.name)
      end
    end

    context 'when the ticket has no agent' do
      it 'does not include the agent in the output' do
        allow(ticket).to receive(:agent).and_return(nil)
        allow(ticket).to receive(:requester).and_return(@user)
        allow(ticket).to receive(:created_on).and_return(Time.zone.today.to_s)

        result = helper.default_info(ticket)
        expect(result).not_to include('Assigned Agent')
      end
    end
  end

  describe '#default_pagination' do
    before do
      paginate['parts'] = [{'is_link' => false, 'title' => '1', 'url' => '/page/1'}, {'is_link' => false, 'title' => '2', 'url' => '/page/2'}]
    end

    context 'when previous page is present' do
      it 'generates pagination links correctly' do
        paginate['previous'] = { 'url' => '/page/previous'}
        allow(helper).to receive(:link_to).and_return('<a href="#">Link</a>')

        result = helper.default_pagination(paginate)
        expect(result).to include('<ul>')
        expect(result).to include('<li class="prev"><a href="#">Link</a></li>')
      end
    end

    context 'when there are no previous pages and next page present' do
      it 'shows disabled previous button' do
        paginate['current_page'] = '1'
        paginate['previous'] = nil
        paginate['next'] = { 'url' => '/page/previous'}

        result = helper.default_pagination(paginate)
        expect(result).to include('<li class="prev disabled"><a>&laquo; Previous</a></li>')
        expect(result).to include('<li class="disabled gap"><a>1</a></li>')
      end
    end

    context 'when there are no next pages' do
      it 'shows disabled next button' do
        paginate['next'] = nil

        result = helper.default_pagination(paginate)
        expect(result).to include('<li class="next disabled"><a>Next &raquo;</a></li>')
      end
    end
  end

  describe '#windowed_links' do
    it 'returns a set of windowed page links' do
      allow(helper).to receive(:visible_page_numbers).and_return([1, 2, 3, 4, 5])

      result = helper.windowed_links
      expect(result).to include('<a>1</a>')
      expect(result).to include('<a>2</a>')
    end
  end

  describe '#visible_page_numbers' do
    it 'calculates visible page numbers correctly' do
      result = helper.visible_page_numbers(5, 10)
      expect(result).to eq([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    end
  end

  describe '#login_via_google' do
    context 'when google sign-in is included' do
      it 'returns a google login link' do
        allow(Account.current).to receive(:features_included?).with(:google_signin).and_return(true)

        result = helper.login_via_google('Sign in with Google')
        expect(result).to include('icon-google-signin')
        expect(result).to include('/google/login')
      end
    end

    context 'when google sign-in is not included' do
      it 'returns nil' do
        allow(Account.current).to receive(:features_included?).with(:google_signin).and_return(false)

        result = helper.login_via_google('Sign in with Google')
        expect(result).to be_nil
      end
    end
  end

  describe '#brief' do
    context 'when the ticket has a requester and the current user is not the requester' do
      it 'returns the brief ticket info with requester name and created date' do
        allow(ticket).to receive(:requester).and_return(requester)
        allow(ticket).to receive(:[]).with('requester').and_return(requester)
        allow(ticket).to receive(:[]).with('created_on').and_return(Time.zone.today.to_s)
        allow(ticket).to receive(:[]).with('freshness').and_return(:new)
        allow(I18n).to receive(:t).with('ticket.portal_created_on', username: @user.name, date: Time.zone.today.to_s).and_return("Created by #{@user.name} on today")

        result = helper.brief(ticket)
        expect(result).to include("Created by #{@user.name} on today")
      end
    end

    context 'when the ticket requester is nil' do
      it 'returns the brief ticket info with same user message' do
        allow(ticket).to receive(:requester).and_return(nil)
        allow(ticket).to receive(:[]).with('created_on').and_return(Time.zone.today.to_s)
        allow(ticket).to receive(:[]).with('freshness').and_return(:new)
        allow(I18n).to receive(:t).with('ticket.portal_created_on_same_user', date: Time.zone.today.to_s).and_return("Created by #{@user.name} on today")

        result = helper.brief(ticket)
        expect(result).to include("Created by #{@user.name} on today")
      end
    end

    context 'when the ticket has an assigned agent and is not fresh' do
      it 'includes the assigned agent info' do
        allow(ticket).to receive(:requester).and_return(nil)
        allow(ticket).to receive(:[]).with('created_on').and_return(Time.zone.today.to_s)
        allow(ticket).to receive(:[]).with('freshness').and_return(:not_new)
        allow(ticket).to receive(:[]).with('agent').and_return(requester)
        allow(I18n).to receive(:t).with('ticket.portal_created_on_same_user', date: Time.zone.today.to_s).and_return("Created by #{@user.name} on today")
        allow(I18n).to receive(:t).with('ticket.assigned_agent').and_return("Created by #{@user.name} on today")

        result = helper.brief(ticket)
        expect(result).to include(@user.name)
      end
    end
  end
end
