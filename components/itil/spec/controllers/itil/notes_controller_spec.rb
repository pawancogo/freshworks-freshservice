require_relative '../../spec_helper'

describe Itil::NotesController do
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

    setup :activate_authlogic 

    before(:each) { login_admin }
    
    before_all do
        @cname = 'note' 
        @nscname = "itil_note"
        @identifier = :body_html
        @path = "itil/notes"
    end

    let(:field) { @identifier.eql?(:body_html) ? 'body' : @identifier  }
    %W(problem change release).each do |parent|

        describe "when parent is #{parent}" do

            before do
                @parent_object = send("create_#{parent}")
                @scoper = @parent_object.notes
                @item_url = "http://#{@account.host}/itil/#{parent.pluralize}/#{@parent_object.display_id}"
                @parent_type = "Itil::#{parent.capitalize}"
                @parent_id = @parent_object.id
            end

            let(:create_helpdesk_params) { 
                itil_note_create_params(
                    :parent_type => @parent_type, 
                    :parent_id => @parent_object.display_id) 
            }
            
            let(:update_helpdesk_params) { 
                itil_note_create_params(
                    :parent_type => @parent_type, 
                    :parent_id => @parent_object.display_id, 
                    :id => create_itil_note(:notable_id => @parent_object.id, :notable_type => @parent_type).id) 
            }

            let(:note) { 
                create_itil_note(
                    :notable_id => @parent_object.id, 
                    :notable_type => @parent_type) 
            }

            describe "#create" do 

                before_all { @format = "js" , @format1 = "widget", @format3 = "all" , @format4 = "json" }

                context "when data is valid" do 
                    it "should create a new record" do
                        c_params = create_helpdesk_params
                        post :create, params: c_params, format: @format[0]
                        notice = I18n.t(:"flash.general.create.success", :human_name => @cname.humanize.downcase)
                        flash[:notice].should =~ /#{notice}/
                        response.should render_template "#{@path}/create"
                        @scoper.reload.find_by( field => create_helpdesk_params[@nscname.to_sym][@identifier]).should_not be_nil
                    end
                    it "should create a new record" do
                        c_params = create_helpdesk_params
                        post :create, params: c_params, format: 'nmobile'
                        expect(response).to be_successful
                    end
                end

                 it 'should not create note in unsupported plan' do
                  allow_any_instance_of(Itil::NotesController).to receive(:requires_feature).and_return(false)
                  (c_params = create_helpdesk_params)[:format] = @format[0]
                  post :create, params: c_params
                  expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                  @account.itil_notes.find_by(id: @parent_id).should be_nil
                end

                context "when data is not valid" do
                    it "should not create - notes" do
                        allow_any_instance_of(Itil::Note).to receive(:save).and_return(false)
                        error = 'cannot be blank'
                        allow_any_instance_of(Itil::Note).to receive(:errors).and_return(
                          ActiveModel::Errors.new(Itil::Note.new).tap { |e| e.add(:name, error) })
                        c_params = create_helpdesk_params.except(:body_html)
                        post :create, params: c_params, format: 'js'
                        expect(response).to be_successful
                        flash = assigns[:item].errors.first.type
                        response.body.should =~ /#{flash}/
                    end
                    it "should render failure in all format" do
                        allow_any_instance_of(Itil::Note).to receive(:save).and_return(false)
                        c_params = create_helpdesk_params
                        post :create, params: c_params, format: @format3, as: :json
                        expect(response).to have_http_status(406)
                    end
                    it "should render failure in json format" do
                        allow_any_instance_of(Itil::Note).to receive(:save).and_return(false)
                        c_params = create_helpdesk_params
                        post :create, params: c_params, format: @format4
                        response.body.should =~ /"status\":false/
                    end
                end

                context '#strong parameters' do
                    it 'should permit only permitted params' do
                        c_params = create_helpdesk_params
                        post :create, params: c_params, format: @format[0]
                        expect(response).to be_successful
                    end

                    it 'should not permit other params' do
                        c_params = create_helpdesk_params
                        c_params[:itil_note][:created_at] = Time.zone.now + 1.day
                        post :create, params: c_params, format: @format[0]
                        expect(response).to be_successful
                        expect(assigns[:item].created_at).not_to eq(c_params[:itil_note][:created_at])
                    end
                end
            end

            describe "#edit" do 
                it "should render edit template" do
                    get :edit, :format => "nmobile", params: { :id => note.id, "#{parent}_id" => @parent_object.display_id }
                    expect(response).to be_successful
                end
            end

            describe "#index" do 
                it "should go to the index page" do
                    get :index, :format => "nmobile", params: { "#{parent}_id" => @parent_object.display_id }
                    expect(response).to be_successful
                end
            end

            describe "#update" do

                before_all { @format = "js" }

                context "when data is valid" do

                    it "should update a record" do
                        u_params = update_helpdesk_params
                        post :update, params: u_params, format: @format
                        notice = I18n.t(:"flash.general.update.success", :human_name => @cname.humanize.downcase)
                        flash[:notice].should =~ /#{notice}/
                        response.should render_template "#{@path}/update"
                        @scoper.reload.find_by(id: update_helpdesk_params[:id]).should_not be_nil
                    end

                end

                context "when data is not valid" do
                    it "should not update and render edit page - notes" do
                        allow_any_instance_of(Itil::Note).to receive(:update).and_return(false)
                        u_params = update_helpdesk_params
                        put :update , params: u_params, format: @format
                        expect(response).to be_successful
                        u_params.has_value?(assigns[:item][:body_html]).should be_falsey
                    end 

                end

            end


            describe "#destroy" do

                it "should destroy note" do
                    delete :destroy, :format => :json, params: { :id => note.id, "#{parent}_id" => @parent_object.display_id }
                    @scoper.reload.find_by(id: note.id).deleted.should be true
                    expect(response).to be_successful
                end

                it "should destroy note in js" do
                    delete :destroy, :format => :js, params: { :id => note.id, "#{parent}_id" => @parent_object.display_id }
                    @scoper.reload.find_by(id: note.id).deleted.should be true
                    msg = I18n.t(:"flash.general.destroy.success", :human_name => :note)
                    flash[:notice].should =~ /#{msg}/
                    expect(response).to be_successful

                end

                it "should destroy note in nmobile" do
                    delete :destroy, :format => :nmobile, params: { :id => note.id, "#{parent}_id" => @parent_object.display_id }
                    @scoper.reload.find_by(id: note.id).deleted.should be true
                    expect(response).to be_successful
                end



            end

        end
    end

    context 'privilege cases for notes' do
      before do
        @parent_object = send('create_change')
        @parent_type = 'Itil::Change'
        @parent_id = @parent_object.id
      end

      let(:create_helpdesk_params) do
        itil_note_create_params(
          parent_type: @parent_type,
          parent_id: @parent_object.display_id)
      end

      let(:update_helpdesk_params) do
        itil_note_create_params(
          parent_type: @parent_type,
          parent_id: @parent_object.display_id,
          id: create_itil_note(notable_id: @parent_object.id, notable_type: @parent_type).id)
      end

      let(:note) do
        create_itil_note(
          notable_id: @parent_object.id,
          notable_type: @parent_type)
      end

      it 'should throw access denied when user does not have permission to update change note' do
        u_params = update_helpdesk_params
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes edit_problems)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        put :update, params: u_params, format: 'nmobile'
        expect(JSON.parse(response.body)['access_denied']).to eq(true)
      end

      it 'should update the notes when user have edit_change permission' do
        u_params = update_helpdesk_params
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes edit_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        put :update, params: u_params, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create private note when user have view privlege only' do
        c_params = create_helpdesk_params
        c_params[:itil_note][:private] = '1'
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        post :create, params: c_params, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create public note when user have view privlege only' do
        c_params = create_helpdesk_params
        c_params[:itil_note][:private] = '0'
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        post :create, params: c_params, format: 'nmobile'
        expect(JSON.parse(response.body)['access_denied']).to eq(true)
      end

      it 'should create note when user have view privlege only' do
        c_params = create_helpdesk_params
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        post :create, params: c_params, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create note when user have edit privilege' do
        c_params = create_helpdesk_params
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes create_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        post :create, params: c_params, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should destroy note with edit prvilege' do
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_changes edit_changes)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        delete :destroy, params: { id: note.id, change_id: @parent_object.display_id }, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create private note with view access for problem' do
        parent_object = send('create_problem')
        parent_type = 'Itil::Problem'
        c_params = itil_note_create_params(parent_type: parent_type, parent_id: parent_object.display_id)
        c_params[:itil_note][:private] = '1'
        role = create_role({ name: Faker::Name.name, privilege_list: %w(view_problems)})
        agent = add_agent(@account, active: 1, role_ids: [role.id])
        allow(User).to receive(:current).and_return(agent)
        post :create, params: c_params, format: 'nmobile'
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
end

describe Itil::ItilModuleNoteDrop do
    include Itil::ItilModuleHelper
    include Itil::ChangeHelper

    before do
      @change = create_change
      @note = create_itil_note(notable_id: @change.id, notable_type: 'Itil::Change', body: 'Test Note')
    end

    it 'ModuleNoteDrop' do
        note_drop = @note.to_liquid
        note_drop.id.should be(@note.id)
        note_drop.commenter.id.should be_eql(@note.user.id)
        note_drop.body_text.should be_eql(Nokogiri::HTML(CGI.unescapeHTML(@note.body_html)).content)
    end
end
