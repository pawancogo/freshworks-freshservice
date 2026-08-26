# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

require 'spec_helper'

describe Support::OffboardingController do
  include TicketHelper
  include Itil::OthersRedis
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include OffboardingHelper
  include APIAuthHelper
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include Itil::AttachmentHelper
  include Helpdesk::AttachmentDownload::Helper

  setup :activate_authlogic

  before_all do
    setup_common_data
  end

  before(:each) do
    log_in(@user)
    @account.clear_offboarding_groups_from_cache
  end

  describe 'when offboarding request setup with attachment field' do
    before_all do
      update_form_group(@account, [@requester_group.id])
      @account.employee_offboarding_form.clear_eof_groups
      @account.reload
    end

    before(:each) do
      @account.make_current
      @account.employee_offboarding_form.update_active(true)
      allow(controller).to receive(:check_owner).and_return(true)
    end

    context 'Basic scenarios' do
      before(:each) do
        @ofb_attachment = setup_offboarding_attachment
        allow(controller).to receive(:require_feature).and_return(true)
      end

      it 'creates an offboarding request with attachment field' do
        create_offboarding_request
      end

      it 'creates an offboarding request with attachment field and ticket is raised' do
        instance = Offboarding::OffboardingData.new
        attach_id = Account.current.itil_attachments.first.id
        instance.instance_variable_set(:@field_associated_attachments, { "#{attach_id}" => [{name: 'cf_attach1'}] })
        actor_form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = build_form_data(actor_form.fields)
        post :create, params: { 'actor' => @initiator_id, 'actor_data_attributes' => form_data.to_json }
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(Offboarding::TicketWorker, {offboarding_req_id: @account.offboarding_requests.last.id})
        end
        data = @account.tickets.find(@account.offboarding_requests.last.ticket_id).offboarding_data
        field_data = @account.offboarding_requests.last.actor_data.first.field_data.select { |item| item['type'] == 1014 }
        field_data.first['value'] = Account.current.itil_attachments.first.id.to_s
        data.field_data = field_data
        data.save
        instance.send(:fetch_field_associated_attachments, data.field_data)
      end

    end
  end

  def setup_common_data
    @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
    @requester_group = add_requester_group(@account)
    requester_group_mappings = @requester_group.requester_group_mappings
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @user = User.find(requester_group_mappings.first.requester_id)
    delete_all_actors_with_forms if @account.employee_offboarding_form.nil?
    create_v2_fields_and_actors_with_attachment

    @account.employee_offboarding_form.update_active(true)

    @tmp_name = 'Test Template'
    @parent_template = of_parent_template || create_offboarding_template({name: @tmp_name}, true)
    @template = create_offboarding_template({name: 'Child Template'})
  end

  def teardown_setup_data
    @account.reload
    @requester_group.destroy
    @account.offboarding_requests.destroy_all
    @account.offboarding_templates.delete_all
    delete_all_actors_with_forms
  end

  def setup_offboarding_attachment
    build_itil_attachment('UserDraft')
  end

  def create_offboarding_request
    form = @account.employee_offboarding_form.actor_form(@initiator_id)
    form_data = construct_form_data(form.fields)
    post :create, params: { actor: @initiator_id, actor_data_attributes: form_data.to_json }
  end
end
