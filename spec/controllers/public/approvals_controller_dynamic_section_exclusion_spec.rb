# frozen_string_literal: true

require 'spec_helper'

describe Public::ApprovalsController, type: :controller do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include AttachmentHelper
  include MobileHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Itil::ApprovalHelper
  include Itil::ApprovalsMicroserviceHelper
  include Ticket::TicketFieldsSpecHelper

  setup :activate_authlogic
  let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }

  before(:each) do
    stub_attachment_virus_check
  end

  describe 'dynamic section exclusion for approver-visible fields (#build_excluded_section_field_ids)' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    it 'returns empty set when dynamic_sections is disabled' do
      allow(@account).to receive(:features_included?).with(:dynamic_sections).and_return(false)
      ticket = instance_double(Helpdesk::Ticket)
      controller_instance.instance_variable_set(:@parent, ticket)
      controller_instance.instance_variable_set(:@all_fields, [])

      expect(controller_instance.send(:build_excluded_section_field_ids)).to eq(Set.new)
    end

    context 'when dynamic_sections is enabled' do
      before do
        allow(@account).to receive(:features_included?).with(:dynamic_sections).and_return(true)
      end

      it 'returns empty set when no fields have dynamic sections (parent_field_ids empty)' do
        controller_instance.instance_variable_set(:@parent, ticket_for_section_exclusion)
        controller_instance.instance_variable_set(:@all_fields, [])

        expect(controller_instance.send(:build_excluded_section_field_ids)).to eq(Set.new)
      end

      let(:ticket_for_section_exclusion) do
        t = double('ticket_for_section_exclusion')
        allow(t).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        t
      end

      let(:parent_cf_name) { 'cf_section_parent' }

      context 'when one branch is selected and another branch exists' do
        let(:parent_dropdown_field_id) { 11_000 }
        let(:active_section_id) { 11_010 }
        let(:inactive_section_id) { 11_020 }
        let(:selected_picklist_label) { 'Hardware' }
        let(:other_picklist_label) { 'Software' }
        let(:active_branch_child_base_field_ids) { [11_101, 11_102, 11_103] }
        let(:inactive_branch_only_base_field_id) { 11_201 }

        let(:mapping_for_active_section) do
          double(
            "picklist_mapping_section_#{active_section_id}",
            section_id: active_section_id,
            ticket_picklist_value: double(value: selected_picklist_label)
          )
        end

        let(:mapping_for_inactive_section) do
          double(
            "picklist_mapping_section_#{inactive_section_id}",
            section_id: inactive_section_id,
            ticket_picklist_value: double(value: other_picklist_label)
          )
        end

        let(:active_section) do
          double(
            "dynamic_section_#{active_section_id}",
            id: active_section_id,
            section_picklist_mappings: [mapping_for_active_section],
            section_fields: active_branch_child_base_field_ids.map do |base_id|
              double("section_field_#{base_id}", base_field_id: base_id)
            end
          )
        end

        let(:inactive_section) do
          double(
            "dynamic_section_#{inactive_section_id}",
            id: inactive_section_id,
            section_picklist_mappings: [mapping_for_inactive_section],
            section_fields: [double("section_field_#{inactive_branch_only_base_field_id}", base_field_id: inactive_branch_only_base_field_id)]
          )
        end

        let(:section_parent_field) do
          f = double('section_parent_ticket_field')
          allow(f).to receive(:id).and_return(parent_dropdown_field_id)
          allow(f).to receive(:name).and_return(parent_cf_name)
          allow(f).to receive(:has_section?).and_return(true)
          allow(f).to receive(:sections).and_return([active_section, inactive_section])
          f
        end

        before do
          controller_instance.instance_variable_set(:@parent, ticket_for_section_exclusion)
          controller_instance.instance_variable_set(:@all_fields, [section_parent_field])
          allow(ticket_for_section_exclusion).to receive(:custom_field).with(:value_as_str).and_return(
            parent_cf_name => selected_picklist_label
          )
          allow(controller_instance).to receive(:section_parent_fields_with_sections)
            .with([parent_dropdown_field_id])
            .and_return([section_parent_field])
        end

        it 'excludes only inactive section base_field_ids when active section has multiple fields' do
          excluded = controller_instance.send(:build_excluded_section_field_ids)

          expect(excluded).to contain_exactly(inactive_branch_only_base_field_id)
          expect(excluded).not_to include(*active_branch_child_base_field_ids)
        end
      end

      context 'when no picklist choice is selected for the parent field' do
        let(:parent_dropdown_field_id) { 22_000 }
        let(:section_id) { 22_010 }
        let(:placeholder_picklist_label) { 'Any' }
        let(:section_child_base_field_ids) { [22_301, 22_302] }

        let(:section_picklist_mapping) do
          double(
            "picklist_mapping_section_#{section_id}",
            section_id: section_id,
            ticket_picklist_value: double(value: placeholder_picklist_label)
          )
        end

        let(:dynamic_section) do
          double(
            "dynamic_section_#{section_id}",
            id: section_id,
            section_picklist_mappings: [section_picklist_mapping],
            section_fields: section_child_base_field_ids.map do |base_id|
              double("section_field_#{base_id}", base_field_id: base_id)
            end
          )
        end

        let(:section_parent_field) do
          f = double('section_parent_ticket_field')
          allow(f).to receive(:id).and_return(parent_dropdown_field_id)
          allow(f).to receive(:name).and_return(parent_cf_name)
          allow(f).to receive(:has_section?).and_return(true)
          allow(f).to receive(:sections).and_return([dynamic_section])
          f
        end

        before do
          controller_instance.instance_variable_set(:@parent, ticket_for_section_exclusion)
          controller_instance.instance_variable_set(:@all_fields, [section_parent_field])
          allow(ticket_for_section_exclusion).to receive(:custom_field).with(:value_as_str).and_return(
            parent_cf_name => nil
          )
          allow(controller_instance).to receive(:section_parent_fields_with_sections)
            .with([parent_dropdown_field_id])
            .and_return([section_parent_field])
        end

        it 'excludes all section children when no choice is selected' do
          excluded = controller_instance.send(:build_excluded_section_field_ids)
          expect(excluded).to match_array(section_child_base_field_ids)
        end
      end
    end

    context 'nmobile #show public approval payload (integration)' do
      before do
        @account.make_current
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        allow(@controller).to receive(:render_item_show?).and_return(true)
        @account.clear_ticket_fields_from_cache
      end

      it 'omits inactive dynamic-section approver fields from custom_fields on public approval JSON' do
        had_dynamic_sections = @account.features_included?(:dynamic_sections)
        @account.add_features(['dynamic_sections']) unless had_dynamic_sections

        suffix = SecureRandom.hex(4)
        Workspace.primary_workspace.make_current

        parent_dropdown = create_custom_dropdown_field_and_add_section(
          name: "ds_parent_int_#{suffix}",
          first_choice: 'ChoiceAInt',
          second_choice: 'ChoiceBInt',
          skip_delete_section_field: true
        )

        pv1 = parent_dropdown.picklist_values.find_by!(value: 'ChoiceAInt')
        pv2 = parent_dropdown.picklist_values.find_by!(value: 'ChoiceBInt')
        section_a = parent_dropdown.sections.first
        Helpdesk::SectionPicklistValueMapping.find_or_create_by!(
          section_id: section_a.id,
          account_id: @account.id,
          picklist_id: pv1.id,
          picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]
        )

        section_b = FactoryBot.create(:section,
                                      account_id: @account.id,
                                      field_id: parent_dropdown.id,
                                      field_type: Helpdesk::Section::SECTION_TYPES[:ticket],
                                      label: "#{random_ticket_field_label(12)}_bint_#{suffix}")
        section_b.section_picklist_mappings.create!(
          account_id: @account.id,
          picklist_id: pv2.id,
          picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]
        )

        field_x = create_custom_field_ticket("approval_ds_int_x_#{suffix}", :text, section: true)
        field_y = create_custom_field_ticket("approval_ds_int_y_#{suffix}", :text, section: true)

        Helpdesk::SectionField.create!(
          account_id: @account.id,
          section_id: section_a.id,
          base_field_id: field_x.id,
          base_field_type: 'Helpdesk::TicketField',
          position: 1
        )
        Helpdesk::SectionField.create!(
          account_id: @account.id,
          section_id: section_b.id,
          base_field_id: field_y.id,
          base_field_type: 'Helpdesk::TicketField',
          position: 1
        )

        meta = { visible_in_approvals_page: true }
        [field_x, field_y].each do |f|
          fo = f.field_options.is_a?(Hash) ? f.field_options.with_indifferent_access : JSON.parse(f.field_options || '{}').with_indifferent_access
          fo[:meta] = (fo[:meta] || {}).merge(meta)
          f.write_attribute('field_options', fo.to_json)
          f.save!
        end

        parent_dropdown.reload
        clear_ticket_field_cache

        ticket1 = create_ticket(
          ticket_type: 'Incident',
          custom_field: {
            parent_dropdown.name => 'ChoiceAInt',
            field_x.name => 'Branch A integration value'
          }
        )

        approval = FactoryBot.create(:itil_approvals,
                                     user: @agent,
                                     member: users.first,
                                     approvable_id: ticket1.id,
                                     approvable_type: 'Helpdesk::Ticket',
                                     approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                     approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        token = approval.generate_jwt_token

        allow_any_instance_of(Workspace).to receive(:active_ticket_fields_from_cache).and_wrap_original do |original, *args, &block|
          cached = original.call(*args, &block)
          next cached if cached.blank?

          ids = cached.map(&:id)
          test_field_ids = [parent_dropdown.id, field_x.id, field_y.id]
          next cached unless (ids & test_field_ids).any?

          by_id = Helpdesk::TicketField
            .where(id: ids)
            .includes(:flexifield_def_entry, sections: [:section_picklist_mappings, { section_fields: :base_field }])
            .index_by(&:id)

          cached.map do |f|
            field = by_id[f.id] || f
            raw = field.try(:read_attribute, :field_options)
            raw = field.field_options if raw.nil? && field.respond_to?(:field_options)
            parsed =
              case raw
              when nil, ''
                {}
              when String
                (JSON.parse(raw) rescue {})
              when Hash
                raw
              else
                {}
              end
            parsed = {} unless parsed.is_a?(Hash)
            field.define_singleton_method(:field_options) { parsed }
            field
          end
        end

        put :show, params: { value: token, id: 'token', do_not_redirect_to_approvable: 'true' }, format: 'nmobile'

        result = JSON.parse(response.body)
        expect(result.keys).to include('approval')
        custom_fields = result.dig('approval', 'approvable', 'custom_fields') || []
        values = custom_fields.map { |h| h['value'] }
        labels = custom_fields.map { |h| h['label'] }

        expect(values).to include('Branch A integration value')
        expect(labels).not_to include(field_y.label_in_portal, field_y.label)
      ensure
        @account.remove_features(['dynamic_sections']) unless had_dynamic_sections
        @account.clear_ticket_fields_from_cache
      end
    end
  end
end
