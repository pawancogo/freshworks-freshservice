# frozen_string_literal: true

require 'spec_helper'
RSpec.describe HelpdeskSystem do

  let(:dummy_class) do
    Class.new do
      include HelpdeskSystem
      attr_accessor :items

      def initialize(items)
        @items = items
      end

      def exposed_check_destroy_permission
        check_destroy_permission
      end
    end
  end

  describe '#template_priv?' do
    let(:item) do
      double('Item',
        is_parent_template?: true,
        template_type: 1,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      )
    end

    context 'when user workspace has manage_ticket_templates privilege' do
      it 'returns true' do
        allow(Itil::FormTemplate::PARENT_TEMPLATES.class).to receive(:invert).and_return({ 1 => :ticket })
        obj = Object.new
        obj.extend(HelpdeskSystem)
        allow(obj).to receive(:privilege?).with(:manage_ticket_templates, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }).and_return(true)
        expect(obj.send(:template_priv?, item)).to be_truthy
      end
    end

    context 'when user workspace does not have manage_ticket_templates privilege' do
      it 'returns false' do
        obj = Object.new
        obj.extend(HelpdeskSystem)
        allow(obj).to receive(:privilege?).with(:manage_ticket_templates, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }).and_return(false)
        expect(obj.send(:template_priv?, item)).to be_falsy
      end
    end
  end

  describe '#check_destroy_permission' do
    context 'when the attachment is a cloud file' do
      it 'returns true if the user has the privilege' do
        droppable = instance_double(Solution::Article, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::CloudFile, droppable: droppable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:droppable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(true)
        allow(droppable).to receive(:is_a?).with(anything).and_return(false)
        allow(droppable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).and_return(true)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(true)
      end
      it 'returns false if the user does not have the privilege' do
        droppable = instance_double(Solution::Article, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::CloudFile, droppable: droppable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:droppable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(true)
        allow(droppable).to receive(:is_a?).with(anything).and_return(false)
        allow(droppable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).and_return(false)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(false)
      end
    end

    context 'when the attachment comes from local disk' do
      it 'returns true if the user has the privilege' do
        attachable = instance_double(Solution::Article, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::Attachment, attachable: attachable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:attachable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(false)
        allow(@items.first).to receive(:attachable_type).and_return('Image_Upload')
        allow(attachable).to receive(:is_a?).with(anything).and_return(false)
        allow(attachable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).and_return(true)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(true)
      end
      it 'returns false if the user does not have the privilege' do
        attachable = instance_double(Solution::Article, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::Attachment, attachable: attachable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:attachable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(false)
        allow(@items.first).to receive(:attachable_type).and_return('Image_Upload')
        allow(attachable).to receive(:is_a?).with(anything).and_return(false)
        allow(attachable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).and_return(false)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(false)
      end
    end

    context 'when the article is in drafts folder in default category' do
      it 'returns true if the user has the privilege' do
        attachable = instance_double(Solution::Article, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::Attachment, attachable: attachable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:attachable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(false)
        allow(@items.first).to receive(:attachable_type).and_return('Image_Upload')
        allow(attachable).to receive(:is_a?).with(anything).and_return(false)
        allow(attachable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).with(:publish_solution, nil, options: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).and_return(false)
        allow_any_instance_of(dummy_class).to receive(:privilege?).with(:publish_solution).and_return(true)
        allow(attachable).to receive(:global_workspace?).and_return(true)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(true)
      end
      it 'returns false if the user does not have the privilege' do
        attachable = instance_double(Solution::Article, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @items = [instance_double(Helpdesk::Attachment, attachable: attachable)]
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:item_association).and_return(:attachable)
        allow(@items.first).to receive(:is_a?).with(Helpdesk::CloudFile).and_return(false)
        allow(@items.first).to receive(:attachable_type).and_return('Image_Upload')
        allow(attachable).to receive(:is_a?).with(anything).and_return(false)
        allow(attachable).to receive(:is_a?).with(Solution::Article).and_return(true)
        allow_any_instance_of(dummy_class).to receive(:privilege?).with(:publish_solution, nil, options: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).and_return(false)
        allow_any_instance_of(dummy_class).to receive(:privilege?).with(:publish_solution).and_return(false)
        allow(attachable).to receive(:global_workspace?).and_return(true)
        test_class = dummy_class.new(@items)
        response = test_class.exposed_check_destroy_permission
        expect(response).to be(false)
      end
    end
  end
end
