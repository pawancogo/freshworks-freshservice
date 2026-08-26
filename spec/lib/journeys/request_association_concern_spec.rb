# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Journeys::RequestAssociationConcern, type: :unit do
  include TicketHelper
  include Seeds::Helper::HelpdeskTicketSources
  include TicketConstants

  setup :activate_authlogic

  let(:test_class) do
    Class.new do
      include Journeys::RequestAssociationConcern
    end
  end

  let(:test_instance) { test_class.new }
  let(:source_entity_id) { 456 }
  let(:ticket) do
    ticket = create_ticket(source: 19)
    ticket.save! if ticket.respond_to?(:save!)
    ticket
  end
  let(:non_journey_ticket) do
    ticket = create_ticket(source: 2)
    ticket.save! if ticket.respond_to?(:save!)
    ticket
  end

  before(:each) do
    login_admin
    seed_helpdesk_ticket_sources([[:journey, 'journey', 19, :journeys]])

    @mock_account = double('Account')
    allow(@mock_account).to receive(:id).and_return(1)
    allow(@mock_account).to receive(:account_id).and_return(1)
    allow(@mock_account).to receive(:journeys_enabled?).and_return(true)
    allow(@mock_account).to receive(:department_ids).and_return([])
    allow(@mock_account).to receive(:mode).and_return('default')
    allow(@mock_account).to receive(:restricted_workspace_ids_from_cache).and_return([])
    allow(@mock_account).to receive(:privilege_cache_loggers?).and_return(false)
    allow(Account).to receive(:current).and_return(@mock_account)

    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
    allow(NewRelic::Agent).to receive(:notice_error)

    allow(WorkspaceStrategies::Helpers::User).to receive(:default_privilege?).and_return(false)
    allow(WorkspaceStrategies::Helpers::User).to receive(:default_account_level_privileges).and_return({})

    @mock_user = double('User', id: 1, name: 'Test User', email: 'test@example.com')
    allow(@mock_user).to receive(:save).and_return(true)
    allow(@mock_user).to receive(:reload).and_return(@mock_user)
    allow(@mock_user).to receive(:workspace_users).and_return(double('WorkspaceUsers', build: true))
    allow(FactoryBot).to receive(:build).with(:user, any_args).and_return(@mock_user)

    mock_ticket_body = double('TicketBody')
    mock_resolution_notes = double('ResolutionNotes')
    mock_attachments = double('Attachments')
    allow(mock_attachments).to receive(:build).and_return(double('Attachment'))
    mock_cloud_files = double('CloudFiles')
    allow(mock_cloud_files).to receive(:build).and_return(double('CloudFile'))

    @mock_ticket = double('Ticket', id: 1, display_id: 1, subject: 'Test Ticket', requester_id: 1, account_id: 1)
    allow(@mock_ticket).to receive(:save).and_return(true)
    allow(@mock_ticket).to receive(:save!).and_return(true)
    allow(@mock_ticket).to receive(:save_ticket).and_return(true)
    allow(@mock_ticket).to receive(:source).and_return(19)
    allow(@mock_ticket).to receive(:reload).and_return(@mock_ticket)
    allow(@mock_ticket).to receive(:[]=).and_return(true)
    allow(@mock_ticket).to receive(:[]).and_return(nil)

    allow(@mock_ticket).to receive(:status_page_ref_id=)
    allow(@mock_ticket).to receive(:group_id=)
    allow(@mock_ticket).to receive(:department_id=)
    allow(@mock_ticket).to receive(:deleted=)
    allow(@mock_ticket).to receive(:updated_at=)
    allow(@mock_ticket).to receive(:dex_asset_name=)

    allow(@mock_ticket).to receive(:build_ticket_body).and_return(mock_ticket_body)
    allow(@mock_ticket).to receive(:build_resolution_notes).and_return(mock_resolution_notes)
    allow(@mock_ticket).to receive(:attachments).and_return(mock_attachments)
    allow(@mock_ticket).to receive(:cloud_files).and_return(mock_cloud_files)

    @mock_non_journey_ticket = double('Ticket', id: 2, subject: 'Non-Journey Test Ticket', requester_id: 1, account_id: 1)
    allow(@mock_non_journey_ticket).to receive(:save).and_return(true)
    allow(@mock_non_journey_ticket).to receive(:save!).and_return(true)
    allow(@mock_non_journey_ticket).to receive(:save_ticket).and_return(true)
    allow(@mock_non_journey_ticket).to receive(:source).and_return(2)  # Email source
    allow(@mock_non_journey_ticket).to receive(:reload).and_return(@mock_non_journey_ticket)
    allow(@mock_non_journey_ticket).to receive(:[]=).and_return(true)
    allow(@mock_non_journey_ticket).to receive(:[]).and_return(nil)

    allow(@mock_non_journey_ticket).to receive(:status_page_ref_id=)
    allow(@mock_non_journey_ticket).to receive(:group_id=)
    allow(@mock_non_journey_ticket).to receive(:department_id=)
    allow(@mock_non_journey_ticket).to receive(:deleted=)
    allow(@mock_non_journey_ticket).to receive(:updated_at=)
    allow(@mock_non_journey_ticket).to receive(:dex_asset_name=)

    allow(@mock_non_journey_ticket).to receive(:build_ticket_body).and_return(mock_ticket_body)
    allow(@mock_non_journey_ticket).to receive(:build_resolution_notes).and_return(mock_resolution_notes)
    allow(@mock_non_journey_ticket).to receive(:attachments).and_return(mock_attachments)
    allow(@mock_non_journey_ticket).to receive(:cloud_files).and_return(mock_cloud_files)

    allow(FactoryBot).to receive(:build).with(:ticket, any_args).and_return(@mock_ticket)

    allow(self).to receive(:create_ticket) do |params = {}|
      source = params[:source] || 19
      if source == 2
        @mock_non_journey_ticket
      else
        @mock_ticket
      end
    end

    mock_workspace = double('Workspace', display_id: 2)
    allow(Workspace).to receive(:current).and_return(mock_workspace)
    allow(Workspace).to receive(:primary_workspace_display_id).and_return(2)
  end

  describe '#journey_request_association_type' do
    it 'returns the correct association type' do
      result = test_instance.journey_request_association_type
      expect(result).to eq(Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:journey_request])
    end
  end

  describe '#should_associate_request?' do
    context 'when all conditions are met' do
      it 'returns true' do
        result = test_instance.should_associate_request?(ticket, source_entity_id)
        expect(result).to be true
      end
    end

    context 'when source is not journey' do
      it 'returns false' do
        result = test_instance.should_associate_request?(non_journey_ticket, source_entity_id)
        expect(result).to be false
      end
    end

    context 'when ESM journeys association is disabled' do
      it 'returns false' do
        allow(@mock_account).to receive(:journeys_enabled?).and_return(false)

        result = test_instance.should_associate_request?(ticket, source_entity_id)
        expect(result).to be false
      end
    end

    context 'when source_entity_id is blank' do
      it 'returns false for nil source_entity_id' do
        result = test_instance.should_associate_request?(ticket, nil)
        expect(result).to be false
      end

      it 'returns false for empty string source_entity_id' do
        result = test_instance.should_associate_request?(ticket, '')
        expect(result).to be false
      end
    end
  end

  describe '#associate_request' do
    let(:multi_association_service) { class_double('Itil::MultiAssociationService') }

    before do
      allow(multi_association_service).to receive(:call)
      stub_const('Itil::MultiAssociationService', multi_association_service)
      stub_const('Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES', { journey_request: 'Journey' })
    end

    context 'when conditions are met' do
      it 'calls MultiAssociationService' do
        test_instance.associate_request(ticket, source_entity_id)

        expect(multi_association_service).to have_received(:call).with(
          base_item: ticket,
          associated_items: [source_entity_id],
          associated_item_type: 'Journey',
          action: :link
        )
      end
    end

    context 'when conditions are not met' do
      it 'does not call MultiAssociationService' do
        allow(@mock_account).to receive(:journeys_enabled?).and_return(false)
        expect(multi_association_service).not_to receive(:call)

        test_instance.associate_request(ticket, source_entity_id)
      end
    end

    context 'when exception occurs' do
      it 'logs error and re-raises' do
        error = StandardError.new('Test error')
        allow(multi_association_service).to receive(:call).and_raise(error)

        expect { test_instance.associate_request(ticket, source_entity_id) }.to raise_error(StandardError, 'Test error')
      end
    end
  end

  describe '#should_delete_request_association?' do
    context 'when feature enabled and source_entity_id present' do
      it 'returns false' do
        result = test_instance.should_delete_request_association?(source_entity_id)
        expect(result).to be false
      end
    end

    context 'when feature disabled' do
      it 'returns false' do
        allow(@mock_account).to receive(:journeys_enabled?).and_return(false)

        result = test_instance.should_delete_request_association?(source_entity_id)
        expect(result).to be false
      end
    end

    context 'when feature enabled and source_entity_id blank' do
      it 'returns true for nil' do
        result = test_instance.should_delete_request_association?(nil)
        expect(result).to be true
      end

      it 'returns true for empty string' do
        result = test_instance.should_delete_request_association?('')
        expect(result).to be true
      end
    end
  end

  describe '#delete_request_association' do
    let(:module_mapping) { class_double('Itil::ModuleMapping') }
    let(:query_result) { spy('ActiveRecord::Relation') }
    let(:saved_ticket) do
      ticket = create_ticket(source: 19)
      ticket.save!
      ticket
    end

    before do
      allow(module_mapping).to receive(:where).and_return(query_result)
      allow(query_result).to receive(:exists?).and_return(false)
      allow(query_result).to receive(:destroy_all).and_return(0)
      stub_const('Itil::ModuleMapping', module_mapping)
      stub_const('Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES', { journey_request: 'Journey' })
    end

    context 'when should delete and associations exist' do
      it 'deletes associations' do
        allow(query_result).to receive(:exists?).and_return(true)
        allow(query_result).to receive(:destroy_all).and_return(1)

        test_instance.delete_request_association(saved_ticket, nil)

        expect(module_mapping).to have_received(:where).with(
          primary_item_id: saved_ticket.id,
          primary_item_type: saved_ticket.class.name,
          secondary_item_type: 'Journey'
        )
        expect(query_result).to have_received(:exists?)
      end
    end

    context 'when should delete but no associations exist' do
      it 'logs no associations found' do
        allow(query_result).to receive(:exists?).and_return(false)

        test_instance.delete_request_association(saved_ticket, nil)

        expect(query_result).to have_received(:exists?)
      end
    end

    context 'when should not delete' do
      it 'does not query for associations' do
        test_instance.delete_request_association(saved_ticket, source_entity_id)

        expect(module_mapping).not_to have_received(:where)
      end
    end

    context 'when exception occurs' do
      it 'logs error and reports to NewRelic' do
        error = StandardError.new('Test error')
        allow(query_result).to receive(:exists?).and_raise(error)
        expect(NewRelic::Agent).to receive(:notice_error).with(error, any_args)

        test_instance.delete_request_association(saved_ticket, nil)
      end
    end
  end

  describe '#find_journey_request_for_ticket' do
    let(:module_mapping) { class_double('Itil::ModuleMapping') }
    let(:association) { double('Association', secondary_item_id: 123) }
    let(:saved_ticket) do
      ticket = create_ticket(source: 19)
      ticket.save!
      ticket
    end

    before do
      allow(module_mapping).to receive(:find_by).and_return(association)
      stub_const('Itil::ModuleMapping', module_mapping)
      stub_const('Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES', { journey_request: 'Journey' })
    end

    context 'when feature enabled' do
      it 'finds association' do
        result = test_instance.find_journey_request_for_ticket(saved_ticket)

        expect(module_mapping).to have_received(:find_by).with(
          account_id: saved_ticket.account_id,
          primary_item_id: saved_ticket.id,
          primary_item_type: saved_ticket.class.name,
          secondary_item_type: 'Journey'
        )
        expect(result).to eq(association)
      end
    end

    context 'when feature disabled' do
      it 'returns nil' do
        allow(@mock_account).to receive(:journeys_enabled?).and_return(false)

        result = test_instance.find_journey_request_for_ticket(saved_ticket)
        expect(result).to be_nil
      end
    end
  end

  describe '#get_journey_request_data' do
    let(:association) { double('Association', secondary_item_id: 123, id: 1, secondary_item_type: 'Journey') }
    let(:mock_journey) { double('Journey', id: 123, title: 'Test Journey') }
    let(:saved_ticket) do
      ticket = create_ticket(source: 19)
      ticket.save!
      ticket
    end

    context 'when association exists with secondary_item_id' do
      it 'returns journey via association.secondary_requestable (polymorphic loads via JourneyModelMethods)' do
        allow(test_instance).to receive(:find_journey_request_for_ticket).and_return(association)
        allow(association).to receive(:secondary_requestable).and_return(mock_journey)

        result = test_instance.get_journey_request_data(saved_ticket)

        expect(association).to have_received(:secondary_requestable)
        expect(result).to eq(mock_journey)
      end

      it 'returns nil when secondary_requestable returns nil (journey not found in API)' do
        allow(test_instance).to receive(:find_journey_request_for_ticket).and_return(association)
        allow(association).to receive(:secondary_requestable).and_return(nil)

        result = test_instance.get_journey_request_data(saved_ticket)

        expect(result).to be_nil
      end
    end

    context 'when association exists but no secondary_item_id' do
      it 'returns nil when secondary_requestable returns nil' do
        association_without_id = double('Association', id: 1, secondary_item_id: nil, secondary_item_type: 'Journey')
        allow(test_instance).to receive(:find_journey_request_for_ticket).and_return(association_without_id)
        allow(association_without_id).to receive(:secondary_requestable).and_return(nil)

        result = test_instance.get_journey_request_data(saved_ticket)

        expect(result).to be_nil
      end
    end

    context 'when no association exists' do
      it 'returns nil' do
        allow(test_instance).to receive(:find_journey_request_for_ticket).and_return(nil)

        result = test_instance.get_journey_request_data(saved_ticket)

        expect(result).to be_nil
      end
    end

  end

  describe '#render_journey_request_blueprint' do
    let(:blueprint) { class_double('Journeys::JourneyRequestBlueprint') }
    let(:rendered_data) { [{ 'id' => 1, 'title' => 'Test Journey' }] }

    before do
      allow(blueprint).to receive(:render_as_hash).and_return(rendered_data)
      stub_const('Journeys::JourneyRequestBlueprint', blueprint)
    end

    context 'when journey_data is nil' do
      it 'returns empty array' do
        result = test_instance.render_journey_request_blueprint(nil)
        expect(result).to eq([])
      end
    end

    context 'when journey_data is single object' do
      it 'converts to array and renders' do
        journey_data = double('JourneyData')

        result = test_instance.render_journey_request_blueprint(journey_data)

        expect(blueprint).to have_received(:render_as_hash).with([journey_data], { view: :ticket_assoc_response })
        expect(result).to eq(rendered_data)
      end
    end

    context 'when journey_data is array' do
      it 'renders directly' do
        journey_array = [double('Journey1'), double('Journey2')]

        result = test_instance.render_journey_request_blueprint(journey_array)

        expect(blueprint).to have_received(:render_as_hash).with(journey_array, { view: :ticket_assoc_response })
        expect(result).to eq(rendered_data)
      end
    end

    context 'with custom view' do
      it 'uses custom view' do
        journey_data = double('JourneyData')

        result = test_instance.render_journey_request_blueprint(journey_data, view: :custom_view)

        expect(blueprint).to have_received(:render_as_hash).with([journey_data], { view: :custom_view })
        expect(result).to eq(rendered_data)
      end
    end
  end

  describe '#render_user_data' do
    let(:user_blueprint) { class_double('UserBlueprint') }
    let(:rendered_user) { { 'id' => 1, 'name' => 'Test User' } }

    before do
      allow(user_blueprint).to receive(:render_as_hash).and_return(rendered_user)
      stub_const('UserBlueprint', user_blueprint)
    end

    context 'when journey is nil' do
      it 'returns empty hash' do
        result = test_instance.render_user_data(nil)
        expect(result).to eq({})
      end
    end

    context 'when journey has no requester' do
      it 'returns empty hash' do
        journey = double('Journey', requester: nil)

        result = test_instance.render_user_data(journey)
        expect(result).to eq({})
      end
    end

    context 'when journey has requester' do
      it 'renders user data' do
        user = double('User', id: 1, name: 'Test User')
        journey = double('Journey', requester: user)

        result = test_instance.render_user_data(journey)

        expect(user_blueprint).to have_received(:render_as_hash).with(user, { view: :service_bot })
        expect(result).to eq(rendered_user)
      end
    end
  end
end
