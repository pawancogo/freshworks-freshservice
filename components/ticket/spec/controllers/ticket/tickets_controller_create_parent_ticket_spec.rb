# frozen_string_literal: true
# Extracted from tickets_controller_spec.rb (FS-317955 create_parent_ticket) to keep file under time threshold.
require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ConversationsTestHelper
  include ControllerTestHelper
  include EmployeeOnboardingHelper
  include OffboardingHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include ClientHelper
  include UsersHelper
  include RolesHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::ProductHelper
  include SurveysHelper
  include WorkspacesHelper
  include AutomationsHelper
  include WorkloadHelper
  include AccountHelper
  include Ticket::ChangeAssociationHelper
  include Redis::RedisKeys
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include ConfigHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#create_parent_ticket' do
    before do
      stub_private_api
      allow_any_instance_of(Account).to receive(:itsm_parent_association?).and_return(true)
      allow_any_instance_of(Account).to receive(:related_tickets?).and_return(true)
    end

    let(:parent_ticket_params) do
      # Must include group_id, responder_id (and related) so TicketDelegator validation passes when building the new parent ticket
      ticket_params_hash.merge(
        email: Faker::Internet.email,
        description: Faker::Lorem.paragraph,
        subject: Faker::Lorem.words(number: 5).join(' ')
      )
    end

    context 'valid_child_ticket?' do
      it 'renders 403 when child ticket is not found' do
        allow(controller).to receive(:current_account).and_return(@account)
        controller.params = ActionController::Parameters.new(id: 999_999)
        allow(controller).to receive(:fetch_archived_entity).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:valid_child_ticket?)

        expect(controller).to have_received(:render_request_error).with(:invalid_child_ticket, 403, id: 999_999)
      end

      it 'renders 400 when child ticket is already a minor ticket' do
        child = create_ticket(ticket_params_hash)
        parent = create_ticket(ticket_params_hash)
        association = parent.minor_tickets_association.build(minor_ticket_id: child.id)
        association.save!
        child.reload
        controller.instance_variable_set(:@child_source_ticket, child)
        controller.params = ActionController::Parameters.new(id: child.display_id)
        allow(controller).to receive(:render_request_error)

        controller.send(:valid_child_ticket?)

        expect(controller).to have_received(:render_request_error).with(:ticket_already_has_parent, 400)
      end

      it 'renders 400 when child ticket is already a major ticket' do
        parent = create_ticket(ticket_params_hash)
        child = create_ticket(ticket_params_hash)
        association = parent.minor_tickets_association.build(minor_ticket_id: child.id)
        association.save!
        parent.reload
        controller.instance_variable_set(:@child_source_ticket, parent)
        controller.params = ActionController::Parameters.new(id: parent.display_id)
        allow(controller).to receive(:render_request_error)

        controller.send(:valid_child_ticket?)

        expect(controller).to have_received(:render_request_error).with(:ticket_is_already_parent, 400)
      end
    end

    context 'parent_ticket_creation_allowed_in_it_ws?' do
      it 'returns 403 for business agent in IT workspace' do
        ticket = create_ticket(ticket_params_hash)
        allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(true)
        allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
        allow_any_instance_of(described_class).to receive(:parent_ticket_creation_allowed?).and_return(nil)
        post :create, construct_params({ id: ticket.display_id, actual_action: 'create_parent_ticket' }, parent_ticket_params)
        expect(response.status).to eq(403)
      end
    end

    # Unit: validate_workspace_for_parent_ticket (802-803) — no request, doubles only
    context 'validate_workspace_for_parent_ticket (802-803)' do
      it 'calls render_errors when child ticket workspace_id does not match params' do
        workspace_double = double('Workspace', inactive?: false)
        child_double = double('Ticket', workspace_id: 1, workspace: workspace_double)
        allow(controller).to receive(:render_errors)
        allow(controller).to receive(:cname).and_return(:ticket)
        controller.params = ActionController::Parameters.new(ticket: { workspace_id: 999 })
        controller.instance_variable_set(:@child_source_ticket, child_double)

        controller.send(:validate_workspace_for_parent_ticket)

        expect(controller).to have_received(:render_errors).with({ errors: anything })
      end

      it 'calls render_errors when child ticket workspace is inactive' do
        workspace_double = double('Workspace', inactive?: true)
        child_double = double('Ticket', workspace_id: 1, workspace: workspace_double)
        allow(controller).to receive(:render_errors)
        allow(controller).to receive(:cname).and_return(:ticket)
        controller.params = ActionController::Parameters.new(ticket: { workspace_id: 1 })
        controller.instance_variable_set(:@child_source_ticket, child_double)

        controller.send(:validate_workspace_for_parent_ticket)

        expect(controller).to have_received(:render_errors).with({ parent_ticket: :parent_ticket_inactive_client })
      end
    end

    # Unit: parent_ticket_creation_allowed? (1686) — no request, doubles only
    context 'parent_ticket_creation_allowed? (1686)' do
      it 'calls render_request_error when user lacks edit_ticket_properties on child ticket' do
        child_double = double('Ticket')
        user_double = double('User')
        allow(user_double).to receive(:privilege?).with(:edit_ticket_properties, child_double).and_return(false)
        allow(controller).to receive(:render_request_error)
        allow(User).to receive(:current).and_return(user_double)
        controller.instance_variable_set(:@child_source_ticket, child_double)

        controller.send(:parent_ticket_creation_allowed?)

        expect(controller).to have_received(:render_request_error).with(:access_denied, 403)
      end
    end

    context 'create_parent_ticket? flag behavior' do
      it 'returns false when flag is OFF' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(false)
        controller.params = ActionController::Parameters.new(actual_action: 'create_parent_ticket')

        expect(controller.send(:create_parent_ticket?)).to be false
      end
    end

    context 'associate_child' do
      it 'builds minor_tickets_association and sets association_direction' do
        child_source = create_ticket(ticket_params_hash)
        parent_ticket = create_ticket(ticket_params_hash)
        controller.instance_variable_set(:@child_source_ticket, child_source)
        controller.instance_variable_set(:@item, parent_ticket)

        controller.send(:associate_child)

        child_source.reload
        expect(child_source.minor_ticket?).to be true
        expect(child_source.major_ticket.id).to eq(parent_ticket.id)
      end
    end

    context 'set_render_options_for_create_parent_ticket' do
      it 'sets render_options with parent_ticket root key for private API' do
        stub_private_api
        controller.send(:set_render_options_for_create_parent_ticket)

        render_options = controller.instance_variable_get(:@render_options)
        expect(render_options).to be_present
        expect(render_options[:render_blueprint][:blueprint_options][:root]).to eq(:parent_ticket)
      end

      it 'does not set render_options for public API' do
        stub_public_api
        controller.send(:set_render_options_for_create_parent_ticket)

        render_options = controller.instance_variable_get(:@render_options)
        expect(render_options).to be_nil
      end
    end

    context 'create calls associate_child when create_parent_ticket? (line 189)' do
      it 'calls associate_child during create when create_parent_ticket? is true' do
        item_double = double('Item')
        allow(item_double).to receive(:save_ticket).and_return(true)
        controller.instance_variable_set(:@item, item_double)
        controller.instance_variable_set(:@ticket_delegator, nil)
        controller.instance_variable_set(:@cc_emails, { cc_emails: [] })
        allow(controller).to receive(:valid_after_ui_br_exclusion?).and_return(true)
        allow(controller).to receive(:create_parent_ticket?).and_return(true)
        allow(controller).to receive(:create_child_ticket?).and_return(false)
        allow(controller).to receive(:associate_child)
        allow(controller).to receive(:render_response)
        allow(controller).to receive(:notify_cc_people)

        controller.send(:create)

        expect(controller).to have_received(:associate_child)
      end
    end

    context 'parent_ticket_creation_allowed_in_it_ws?' do
      it 'renders 403 for business agent in IT workspace' do
        child = create_ticket(ticket_params_hash)
        controller.instance_variable_set(:@child_source_ticket, child)
        allow(child.workspace).to receive(:it_like_template?).and_return(true)
        allow(controller).to receive(:current_user).and_return(@agent)
        allow(@agent).to receive(:business_agent?).and_return(true)
        allow(controller).to receive(:render_request_error)
        controller.params = ActionController::Parameters.new(id: child.display_id)

        controller.send(:parent_ticket_creation_allowed_in_it_ws?)

        expect(controller).to have_received(:render_request_error).with(:access_denied, 403, id: child.display_id)
      end

      it 'returns when not a business agent (both sides of && evaluated)' do
        child = create_ticket(ticket_params_hash)
        controller.instance_variable_set(:@child_source_ticket, child)
        allow(child.workspace).to receive(:it_like_template?).and_return(true)
        allow(controller).to receive(:current_user).and_return(@agent)
        allow(@agent).to receive(:business_agent?).and_return(false)
        allow(controller).to receive(:render_request_error)

        controller.send(:parent_ticket_creation_allowed_in_it_ws?)

        expect(controller).not_to have_received(:render_request_error)
      end

      it 'returns when child_source_ticket is nil' do
        controller.instance_variable_set(:@child_source_ticket, nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:parent_ticket_creation_allowed_in_it_ws?)

        expect(controller).not_to have_received(:render_request_error)
      end
    end

    context 'parent_ticket_creation_allowed? positive case (line 1686)' do
      it 'does not render error when user has privilege' do
        child_double = double('Ticket')
        user_double = double('User')
        allow(user_double).to receive(:privilege?).with(:edit_ticket_properties, child_double).and_return(true)
        allow(controller).to receive(:render_request_error)
        allow(User).to receive(:current).and_return(user_double)
        controller.instance_variable_set(:@child_source_ticket, child_double)

        controller.send(:parent_ticket_creation_allowed?)

        expect(controller).not_to have_received(:render_request_error)
      end
    end
  end

  private

  def ticket_params_hash(options: {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    { email: email, description: description, subject: subject,
      priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1, tags: tags,
      due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: {} }
  end
end
