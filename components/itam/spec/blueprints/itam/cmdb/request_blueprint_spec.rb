# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Itam::Cmdb::RequestBlueprint, type: :blueprint do
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itam::AssociatedCisTestHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include Cmdb::CmdbTestHelper
  include DepartmentsTestHelper

  before_all do
    @account.enable_itam_powered_from_device42!
    @agent = @account.agents.first || add_test_agent(@account)
    initialize_association_variables
  end

  after(:all) do
    @account.clear_itam_powered_from_device42!
  end

  describe 'view :central_associations' do
    describe 'Ticket association - Helpdesk::Ticket' do
      let(:ticket) { create_ticket(requester_id: @agent.id) }

      Itam::Cmdb::Request::ITEM_TYPE.each do |item_type_name, item_type_id|
        context "with item_type: #{item_type_name} (#{item_type_id})" do
          let(:cmdb_request) do
            ticket.device42_cmdb_requests.create!(
              item_id: Faker::Number.number(digits: 5),
              item_type: item_type_id,
              added_by: Itam::Cmdb::Request::ADDED_BY[:user]
            )
          end

          it "renders ticket association and #{item_type_name.to_s.singularize} field" do
            json = described_class.render_as_json(cmdb_request, view: :central_associations)

            # Should render ticket association
            expect(json['ticket']).to be_present
            expect(json['ticket']['id']).to eq(ticket.id)

            # Should render item type field
            item_field_key = item_type_name.to_s.singularize
            expect(json[item_field_key]).to be_present
            expect(json[item_field_key]['item_id']).to eq(cmdb_request.item_id)
            expect(json[item_field_key]['category']).to eq(item_type_name.to_s.singularize.humanize)

            # CI field should include associated_tickets_count
            expect(json[item_type_name.to_s.singularize]).to have_key('associated_tickets_count')
            # Ticket field should include associated CI count
            expect(json['ticket']).to have_key("associated_#{item_type_name}_count")
          end
        end
      end
    end

    describe 'Ticket association - Catalog::RequestedItem' do
      let(:category) { create_service_category }
      let(:catalog_item) { create_service_item(category.id) }
      let(:service_request) { create_service_request(requester_id: @agent.id) }
      let(:requested_item) do
        create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      end

      Itam::Cmdb::Request::ITEM_TYPE.each do |item_type_name, item_type_id|
        context "with item_type: #{item_type_name} (#{item_type_id})" do
          let(:cmdb_request) do
            requested_item.device42_cmdb_requests.create!(
              item_id: Faker::Number.number(digits: 5),
              item_type: item_type_id,
              added_by: Itam::Cmdb::Request::ADDED_BY[:user]
            )
          end

          it "renders ticket association via parent_requestable and #{item_type_name.to_s.singularize} field" do
            json = described_class.render_as_json(cmdb_request, view: :central_associations)

            # Should render ticket association (parent of requested item)
            expect(json['ticket']).to be_present
            expect(json['ticket']['id']).to eq(service_request.id)

            # Should render item type field
            item_field_key = item_type_name.to_s.singularize
            expect(json[item_field_key]).to be_present
            expect(json[item_field_key]['item_id']).to eq(cmdb_request.item_id)

            # CI field should include associated_tickets_count
            expect(json[item_type_name.to_s.singularize]).to have_key('associated_tickets_count')
            # Ticket field should include associated CI count
            expect(json['ticket']).to have_key("associated_#{item_type_name}_count")
          end
        end
      end
    end

    describe 'Change associations' do
      let(:change) { create_change(requester_id: @account.requesters.first.id) }

      Itam::Cmdb::Request::ITEM_TYPE.each do |item_type_name, item_type_id|
        context "with item_type: #{item_type_name} (#{item_type_id})" do
          let(:cmdb_request) do
            change.device42_cmdb_requests.create!(
              item_id: Faker::Number.number(digits: 5),
              item_type: item_type_id,
              added_by: Itam::Cmdb::Request::ADDED_BY[:user]
            )
          end

          it "renders change association and #{item_type_name.to_s.singularize} field" do
            json = described_class.render_as_json(cmdb_request, view: :central_associations)

            # Should render change association
            expect(json['change']).to be_present
            expect(json['change']['id']).to eq(change.id)

            # Should render item type field
            item_field_key = item_type_name.to_s.singularize
            expect(json[item_field_key]).to be_present
            expect(json[item_field_key]['item_id']).to eq(cmdb_request.item_id)
            expect(json[item_field_key]['category']).to eq(item_type_name.to_s.singularize.humanize)

            # CI field should include associated_changes_count
            expect(json[item_type_name.to_s.singularize]).to have_key('associated_changes_count')
            # Change field should include associated CI count
            expect(json['change']).to have_key("associated_#{item_type_name}_count")
          end
        end
      end
    end

    describe 'Problem associations' do
      let(:problem) { create_problem(requester_id: @account.requesters.first.id) }

      Itam::Cmdb::Request::ITEM_TYPE.each do |item_type_name, item_type_id|
        context "with item_type: #{item_type_name} (#{item_type_id})" do
          let(:cmdb_request) do
            problem.device42_cmdb_requests.create!(
              item_id: Faker::Number.number(digits: 5),
              item_type: item_type_id,
              added_by: Itam::Cmdb::Request::ADDED_BY[:user]
            )
          end

          it "renders problem association and #{item_type_name.to_s.singularize} field" do
            json = described_class.render_as_json(cmdb_request, view: :central_associations)

            # Should render problem association
            expect(json['problem']).to be_present
            expect(json['problem']['id']).to eq(problem.id)

            # Should render item type field
            item_field_key = item_type_name.to_s.singularize
            expect(json[item_field_key]).to be_present
            expect(json[item_field_key]['item_id']).to eq(cmdb_request.item_id)
            expect(json[item_field_key]['category']).to eq(item_type_name.to_s.singularize.humanize)

            # CI field should include associated_problems_count
            expect(json[item_type_name.to_s.singularize]).to have_key('associated_problems_count')
            # Problem field should include associated CI count
            expect(json['problem']).to have_key("associated_#{item_type_name}_count")
          end
        end
      end
    end

    describe 'Release associations' do
      let(:release) { create_release(requester_id: @account.requesters.first.id) }

      Itam::Cmdb::Request::ITEM_TYPE.each do |item_type_name, item_type_id|
        context "with item_type: #{item_type_name} (#{item_type_id})" do
          let(:cmdb_request) do
            release.device42_cmdb_requests.create!(
              item_id: Faker::Number.number(digits: 5),
              item_type: item_type_id,
              added_by: Itam::Cmdb::Request::ADDED_BY[:user]
            )
          end

          it "renders release association and #{item_type_name.to_s.singularize} field" do
            json = described_class.render_as_json(cmdb_request, view: :central_associations)

            # Should render release association
            expect(json['release']).to be_present
            expect(json['release']['id']).to eq(release.id)

            # Should render item type field
            item_field_key = item_type_name.to_s.singularize
            expect(json[item_field_key]).to be_present
            expect(json[item_field_key]['item_id']).to eq(cmdb_request.item_id)
            expect(json[item_field_key]['category']).to eq(item_type_name.to_s.singularize.humanize)

            # CI field should include associated_releases_count
            expect(json[item_type_name.to_s.singularize]).to have_key('associated_releases_count')
            # Release field should include associated CI count
            expect(json['release']).to have_key("associated_#{item_type_name}_count")
          end

          it "should render empty #{item_type_name.to_s.singularize} count field when itam_powered_from_device42 is disabled" do
            @account.clear_itam_powered_from_device42!
            json = described_class.render_as_json(cmdb_request, view: :central_associations)
            expect(json['release']['id']).to eq(release.id)
            expect(json['release']["associated_#{item_type_name}_count"]).to eq(0)
            @account.enable_itam_powered_from_device42!
          end
        end
      end
    end
  end
end
