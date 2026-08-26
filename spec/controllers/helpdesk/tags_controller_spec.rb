require 'spec_helper'

RSpec.describe Helpdesk::TagsController do
  include TicketHelper
  include GroupHelper
  include SolutionsHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    @group = create_group(@account, {:name => "Merge"})
    @ticket1 = create_ticket({ :status => 2}, @group)
    @tag1=@ticket1.tags.create(:name=> "TagA - #{Faker::Name.name}", :account_id =>@account.id)
    @ticket2 = create_ticket({ :status => 2}, @group)
    @tag2=@ticket2.tags.create(:name=> "TagB - #{Faker::Name.name}", :account_id =>@account.id)
    @tag3=@ticket2.tags.create(:name=> "TagC - #{Faker::Name.name}", :account_id =>@account.id)
    @ticket3 = create_ticket({ :status => 2}, @group)
    @tag3=@ticket3.tags.create(:name=> "TagD - #{Faker::Name.name}", :account_id =>@account.id)
  end

  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
  end

  it "should go to index page" do
    get 'index'
    cookies["tag_sort_key"].to_s.should eql("activity_desc")
    response.should render_template "helpdesk/tags/index"
    response.body.should =~ /Manage Tags/
  end

  it "should go to index page with msp_enabled?" do
    @account.features.msp_plugin.create
    get :index
    expect(cookies['tag_sort_key']).to eq('activity_desc')
    expect(response).to render_template('helpdesk/tags/index')
    expect(response.body).to include('Contact')
  ensure
    @account.features.msp_plugin.destroy
  end

  it 'Should list matching tags when tags_id param is passed' do
    get :index, params: { tag_id: [@tag1.id, @tag2.id] }
    response.should render_template "helpdesk/tags/index"
    response.body.should =~ /Manage Tags/
  end

  it "should not set random filters in cookies" do
    sort_order = "random_order_random_order_random_order_random_order_random_order"
    get :index, params: { sort: sort_order }
    cookies["tag_sort_key"].should_not eq(sort_order)
  end

  it "should show sorted tags" do
    get 'index', params: { :sort=>"name_asc" }
    response.should render_template "helpdesk/tags/_sort_results"
  end

  it "should rename the tag" do
    tag_name="Tag1 - #{Faker::Name.name}"
    put 'rename_tags', params: { :tag_id => @tag1.id,:tag_name => tag_name }
    @account.tags.find_by(id: @tag1.id).name.should be_eql(tag_name)
  end

  it "should not rename the tag if existing_tag name is given" do
    put 'rename_tags', params: { :tag_id => @tag1.id,:tag_name => @tag2.name }
    @account.tags.find_by(id: @tag1.id).name.should_not be_eql(@tag2.name)
    response.body.should =~/existing_tag/
  end

  it 'should rename the tag associated with solution_article' do
    rename_tag = @account.tags.new(name: 'sol_article_tag')
    sol_article = create_solution_article
    sol_article.tags << rename_tag
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.inline! do
      put :rename_tags, params: { tag_id: rename_tag.id, tag_name: 'sol_article_tag_renamed'}
    end
    @account.tags.find_by(id: rename_tag.id).name.should be_eql('sol_article_tag_renamed')
  end

  it 'should merge solution article tags' do
    sol_article1 = create_solution_article
    sol_article2 = create_solution_article
    tag1 = @account.tags.new(name: 'solutionTagA')
    tag2 = @account.tags.new(name: 'solutionTagB')
    sol_article1.tags = [tag1]
    sol_article2.tags = [tag2]
    MergeTags.new.perform( { parent_tag_id: tag1.id, child_tag_id: tag2.id })
    expect(tag1.tag_uses.pluck(:taggable_id)).to be_eql([sol_article1.id, sol_article2.id])
  end

  it "should merge the tags" do
    put :merge_tags, params: { tag_id: @tag1.id, tag_name: @tag2.name }
    expect(@account.tags.find(@tag1.id).deleted).to be_truthy
  end

  it 'should merge the tags when same ticket have both merging tags' do
    ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    ticket2 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    ticket3 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    sol_article1 = create_solution_article
    sol_article2 = create_solution_article
    sol_article3 = create_solution_article
    tag1 = @account.tags.new(name: 'TagA')
    tag2 = @account.tags.new(name: 'TagB')
    ticket1.tags = [tag1, tag2]
    ticket2.tags = [tag1]
    ticket3.tags = [tag2]
    sol_article1.tags = [tag1, tag2]
    sol_article2.tags = [tag1]
    sol_article3.tags = [tag2]
    expect(tag1.tag_uses.pluck(:taggable_id)).to be_eql([ticket1.id, ticket2.id, sol_article1.id, sol_article2.id])
    expect(tag2.tag_uses.pluck(:taggable_id)).to be_eql([ticket1.id, ticket3.id, sol_article1.id, sol_article3.id])

    Sidekiq::Worker.clear_all
    Sidekiq::Testing.inline! do
      put 'merge_tags', params: { tag_id: tag1.id, tag_name: tag2.name }
    end
    expect(tag2.tag_uses.pluck(:taggable_id)).to be_eql([ticket1.id, ticket2.id, ticket3.id, sol_article1.id, sol_article2.id, sol_article3.id])
  end

  it "should remove associated tags" do
    delete :remove_tag, params: { :tag_id=>@tag3.id, :tag_type=> "Helpdesk::Ticket" }
    @account.tags.find_by(id: @tag3.id).tag_uses_count.to_i.should be_eql(0)
  end

  it "should complete tags search automatically" do
    t=@account.tags.where(["name like ?","tag%"])
    r={:results=>t.map{|i| {:id=> i.to_param,:value => i.send("name")}}}.to_json
    get 'autocomplete', params: { :v=>"tag" }, :format => :json
    response.body.should =~/r/
  end

  it 'should not include soft deleted tags on autocomplete' do
    deleted_tag = @account.tags.new(name: 'soft_deleted_tag')
    ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    ticket.tags = [deleted_tag]
    get 'autocomplete', params: { v: 'soft_deleted_tag' }, format: :json
    result = JSON.parse(response.body)
    expect(result['results'].map { |t| t['value'] }).to be_eql(['soft_deleted_tag'])
    deleted_tag.deleted = true
    deleted_tag.save!(validate: false)
    get 'autocomplete', params: { v: "soft_deleted_tag" }, format: :json
    result = JSON.parse(response.body)
    expect(result['results']).to be_eql([])
  end

  it 'Should deny access to destroy tags from global workspace' do
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
    ticket = create_ticket({ status: 2 })
    ticket_tag = ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
    global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    delete :destroy, params: { id: ticket_tag.id, workspace_id: global_workspace.display_id }
    request.flash[:notice].should =~ /#{I18n.t("flash.general.access_denied")}/
  end

  it 'Should access to destroy tags from primary workspace' do
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
    ticket = create_ticket({ status: 2 })
    ticket_tag = ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: ticket_tag.id }
      expect(@account.tag_uses.find_by(tag_id: ticket_tag.id)).to be_nil
    end
  end

  shared_examples 'check_access_denied' do |workspace_id_key|
    let(:workspace_id) { send(workspace_id_key) }

    it 'Should deny access to view the index page for tags' do
      get :index, params: { workspace_id: workspace_id }
      expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
    end

    it 'Should deny access to rename of tags' do
      tag_name = Faker::Name.name
      put :rename_tags, params: { tag_id: @tag1.id, tag_name: tag_name, workspace_id: workspace_id }
      expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
    end

    it "Should deny access to merge the tags" do
      put :merge_tags, params: { tag_id: @tag1.id, tag_name: @tag2.name, workspace_id: workspace_id }
      expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
    end

    it "Should deny access to remove associated tags" do
      delete :remove_tag, params: { tag_id: @tag3.id, tag_type: "Helpdesk::Ticket", workspace_id: workspace_id}
      expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
    end

    it "Should deny access to search automatically" do
      get :autocomplete, params: { v: 'tag', workspace_id: workspace_id }, format: :json
      expect(response.body).to eq({ access_denied: true }.to_json)
    end

    it 'Should deny access to destroy tags' do
      new_user = add_new_user(@account)
      user_tag = new_user.tags.create(name: "User - #{Faker::Name.name}", account_id: @account.id)
      delete :destroy, params: { id: user_tag.id, workspace_id: workspace_id }
      expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
    end
  end

  context 'when accessing tags in the global workspace' do
    let(:workspace_id_key) { Account.current.global_workspace_from_cache.display_id }
    before(:each) do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    include_examples 'check_access_denied', :workspace_id_key
  end

  context "ESM tags" do

    before_all do
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
    end

    it 'should return workspace specific tags' do
      global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      new_user = add_new_user(@account)
      user_tag = new_user.tags.create(name: "User - #{Faker::Name.name}", account_id: @account.id)
      expect(user_tag.tag_uses.first.workspace_id).to be_eql(global_workspace.display_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      memoized_workspace = "@current_workspace_#{@primary_workspace.display_id}"
      Account.current.remove_instance_variable(memoized_workspace) if Account.current.instance_variable_defined?(memoized_workspace)
      ticket = create_ticket({ status: 2, workspace_id: @primary_workspace.display_id })
      ticket_tag = ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
      expect(ticket_tag.tag_uses.first.workspace_id).to be_eql(@primary_workspace.display_id)
      # cache methods for coverage.
      @primary_workspace.memoized_tags
      @primary_workspace.clear_tags_from_cache
      global_workspace.clear_tags_from_cache
      @primary_workspace.memoized_tags
      expect(@primary_workspace.tags_from_cache.count).to eq(@primary_workspace.ws_tags.count)
      expect(global_workspace.tags_from_cache.count).to eq(global_workspace.tags.count)
    end

    it 'Should deny access to destroy tags from primary workspace' do
      new_user = add_new_user(@account)
      user_tag = new_user.tags.create(name: "User - #{Faker::Name.name}", account_id: @account.id)
      log_in(new_user)
      delete :destroy, params: { id: user_tag.id, workspace_id: @primary_workspace.display_id }
      request.flash[:notice].should =~ /#{I18n.t("flash.general.access_denied")}/
    end

    it 'Should destroy tags from primary workspace - admin user' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      ticket = create_ticket({ status: 2, workspace_id: @primary_workspace.display_id })
      ticket_tag = ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
      expect(ticket_tag.tag_uses.first.workspace_id).to be_eql(@primary_workspace.display_id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, params: { id: ticket_tag.id, workspace_id: @primary_workspace.display_id }
      end
      expect(@account.tag_uses.find_by(tag_id: ticket_tag.id)).to be_nil
    end

    it 'Should destroy tags associated with solution article' do
      destroy_tag = @account.tags.new(name: 'delete-tag')
      sol_article = create_solution_article
      sol_article.tags << destroy_tag
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, params: { id: destroy_tag.id, workspace_id: @primary_workspace.display_id }
      end
      expect(@account.tag_uses.find_by(tag_id: destroy_tag.id)).to be_nil
    end
  end

  describe 'MSP tags', account_mode: :msp do
    let(:global_workspace) { Account.current.global_workspace_from_cache }
    let(:tag_name) { Faker::Name.name }
    let(:create_tag) do
      new_user = add_new_user(@account)
      new_user.tags.create(name: "User - #{Faker::Name.name}", account_id: @account.id)
    end

    context 'when accessing tags in the global workspace' do
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

      describe '#index' do
        it 'displays the index page with the correct tags' do
          get :index, params: { workspace_id: workspace_id}
          expect(cookies['tag_sort_key']).to eq('activity_desc')
          expect(response).to render_template('helpdesk/tags/index')
          expect(response.body).to include('Manage Tags')
        end

        it 'fetches all tags for the global workspace' do
          create_tag
          get :index, params: { tag_id: [create_tag.id], workspace_id: workspace_id}
          expect(response.body).to include(ERB::Util.html_escape(create_tag.name))
        end
      end

      describe '#rename_tags' do
        it "allows an admin to rename the tags" do
          put :rename_tags, params: { tag_id: create_tag.id, tag_name: tag_name, workspace_id: workspace_id }
          expect(@account.tags.find_by(id: create_tag.id).name).to eq(tag_name)
        end
      end

      describe '#merge_tags' do
        let!(:tag1) { create_ticket.tags.create(name: Faker::Name.name, account_id: @account.id) }
        let!(:tag2) { create_ticket.tags.create(name: Faker::Name.name, account_id: @account.id) }

        it "allows an admin to merge the tags" do
          expect(SidekiqWorker).to receive(:enqueue).with(MergeTags, { parent_tag_id: tag2.id, child_tag_id: tag1.id})
          allow(SidekiqWorker).to receive(:enqueue).with(TaggableEsUpdate, any_args)
          allow(SidekiqWorker).to receive(:enqueue).with(FreshPipe, any_args)
          put :merge_tags, params: { tag_id: tag1.id, tag_name: tag2.name, workspace_id: workspace_id }
          expect(flash[:notice]).to match(I18n.t('ticket.tags.destroy_enqueue'))
          expect(@account.tags.find(tag1.id)).to be_deleted
        end
      end

      describe '#remove_tag' do
        it 'allows an admin to remove a tag' do
          delete :remove_tag, params: { tag_id: create_tag.id, tag_type: 'User', workspace_id: workspace_id}
          @account.tags.find_by(id: create_tag.id).tag_uses_count.to_i.should be_eql(0)
          expect(parsed_response['tag_uses_removed_count']).to eq(1)
        end
      end

      describe '#autocomplete' do
        it "completes tags search automatically" do
          tags = @account.tags.where("name LIKE ?", "tag%")
          expected_results = {
            results: tags.map { |tag| { id: tag.to_param, value: tag.name } }
          }.to_json
          get :autocomplete, params: { v: "tag", workspace_id: workspace_id }, format: :json
          expect(response.body).to include(expected_results)
        end
      end

      describe '#destroy' do
        it 'admin users can destroys a tag associated with a ticket' do
          allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
          ticket = create_ticket(workspace_id: @primary_workspace.display_id)
          ticket_tag = ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
          expect(ticket_tag.tag_uses.first.workspace_id).to eq(@primary_workspace.display_id)
          expect(SidekiqWorker).to receive(:enqueue).with(DestroyTags, { tag_ids: [ticket_tag.id], workspace_id: workspace_id })
          delete :destroy, params: { id: ticket_tag.id, workspace_id: workspace_id }
        end

        it 'admin users can destroy tags associated with solution article' do
          sol_article = create_solution_article
          sol_article.tags << create_tag
          expect(SidekiqWorker).to receive(:enqueue).with(DestroyTags, { tag_ids: [create_tag.id], workspace_id: workspace_id })
          delete :destroy, params: { id: create_tag.id, workspace_id: workspace_id }
        end

        it 'admin users can destroy tags associated with contacts' do
          contacts = add_new_user(@account)
          contacts.tags << create_tag
          expect(SidekiqWorker).to receive(:enqueue).with(DestroyTags, { tag_ids: [create_tag.id], workspace_id: workspace_id })
          delete :destroy, params: { id: create_tag.id, workspace_id: workspace_id }
        end
      end
    end

    context 'when accessing tags in the msp client' do
      let(:workspace_id_key) { @account.msp_client.display_id }
      include_examples 'check_access_denied', :workspace_id_key
    end
  end
end
