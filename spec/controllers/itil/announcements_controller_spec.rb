require 'spec_helper'

describe Itil::AnnouncementsController do
	include Itil::AnnouncementHelper
	setup :activate_authlogic

	before :each do
		log_in(@agent)
	end

  # Requester group rows have no stable SQL order; compare payloads with sorted pairs/options.
  def sort_legacy_groups_and_depts(structure)
    structure.map { |label, pairs| [label, pairs.sort_by(&:first)] }
  end

  def sort_ember_groups_and_depts(groups)
    groups.map do |g|
      { groupName: g[:groupName], options: g[:options].sort_by { |o| o[:id] } }
    end
  end

  describe 'fetch groups and departments actions' do
    describe 'fetch_groups_and_depts' do
      it 'should fetch groups and depts for legacy' do
        get :fetch_groups_and_depts, params: { is_legacy: true }
        expect(response).to be_successful
        expected = sort_legacy_groups_and_depts(collect_groups_and_depts)
        actual = sort_legacy_groups_and_depts(JSON.parse(response.body))
        assert_equal actual, expected
      end
      it 'should fetch groups and depts for ember' do
        get :fetch_groups_and_depts
        expect(response).to be_successful
        expected = sort_ember_groups_and_depts(collect_groups_and_depts_with_key_value)
        actual = sort_ember_groups_and_depts(JSON.parse(response.body, symbolize_names: true))
        assert_equal actual, expected
      end
    end

    describe 'fetch_groups_and_depts_autocomplete' do
      it 'should fetch groups and departments for autocomplete' do
        get :fetch_groups_and_depts_autocomplete, params: { q: 'H' }
        expect(response).to be_successful
        assert_equal response.body, collect_groups_and_depts_autocomplete('H').to_json
      end
    end
  end
end
