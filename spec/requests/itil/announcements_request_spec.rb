# frozen_string_literal: true

require 'spec_helper'
RSpec.describe '/itil/announcements routes', type: :request do
  describe '/itil/announcements/:id' do
    context 'when id is a positive integer' do
      it 'redirects to /a/dashboard/announcements/%{id}' do
        get('/itil/announcements/1')
        expect(response).to redirect_to('/a/dashboard/announcements/1')
      end
    end
  end
  describe '/itil/announcements/fetch_groups_and_depts' do
    it 'routes to /itil/announcements#fetch_groups_and_depts' do
      get('/itil/announcements/fetch_groups_and_depts.json')
      expect(controller.class).to eql(Itil::AnnouncementsController)
      expect(controller.action_name).to eql('fetch_groups_and_depts')
    end
  end
  describe '/itil/announcements/fetch_groups_and_depts_autocomplete' do
    it 'routes to /itil/announcements#fetch_groups_and_depts_autocomplete' do
      get('/itil/announcements/fetch_groups_and_depts_autocomplete.json')
      expect(controller.class).to eql(Itil::AnnouncementsController)
      expect(controller.action_name).to eql('fetch_groups_and_depts_autocomplete')
    end
  end
end
