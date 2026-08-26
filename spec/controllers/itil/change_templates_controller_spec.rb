require 'spec_helper'

RSpec.describe Itil::ChangeTemplatesController do
  include ChangeTemplateHelper
  include AttachmentHelper
  include MobileHelper
  include GroupHelper

  setup :activate_authlogic

  before_all do
    @account.change_templates.each {|tt| tt.destroy }
    @template_name = "Testing Change Template"
    @template_name1 = "Testing Change Template with attachment"
    create_sample_chn_templates
  end

  before(:each) do
    login_admin
    stub_attachment_virus_check
    @account.features.form_templates.create
  end

  it "should display the change template index page" do
    get :index
    response.should render_template "itil/change_templates/index"
  end

  it "should render new change template form" do
    get :new
    response.body.should =~ /New Change Template/
    expect(response).to be_successful
  end

  it "should create a new template" do
    id = @account.id
    file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
    post :create, params: {:itil_form_template => {:name=>@template_name, :description=>Faker::Lorem.sentence(word_count: 2),
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]},
                                                :chn_planning_templates_attributes =>{
                                                  :backout_plan_attributes =>{:description => Faker::Lorem.paragraph, :attachments_attributes => [{:content => file[:content]}]},
                                                  :change_impact_attributes =>{:description => Faker::Lorem.paragraph}
                                                  }
                                                },
                  :template_data => {:custom_field => {:"serial_number_#{id}" => "123", :"branch_#{id}" => Faker::Lorem.sentence(word_count: 1),
                                                       :"additional_info_#{id}" => Faker::Lorem.paragraph, 
                                                       :"date_#{id}" => "28 Mar, 2016",:"average_#{id}" => "34.56", 
                                                       :"availability_#{id}" => "1" },
                                    :subject =>"sub from template", :status=>"2", :ticket_type=>"Lead", :group_id=>"4", 
                                    :responder_id=>"735", :priority=>"1", :tags => "jeju",
                                    :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                    :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')},
                                                     {:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                                    }
                  }
    flash[:notice].should =~ /The template has been created./
    template = @account.change_templates.find_by(name: @template_name)
    template.should_not be_nil
    template[:template_data][:subject].should eql "sub from template"
    template[:template_data][:"average_#{id}"].should eql "34.56"
    template.accessible.should_not be_nil
    template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    template.attachments.size.should be_eql(2)
  end

  it "should update the template" do
    @template = @all_agents_template
    id = @account.id
    template_name = "update_template"
    file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
    put :update, params: {:itil_form_template => {:name=> template_name, :description=>@template.name, 
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                  :group_ids=>[@groups[2].id, @groups[1].id], :id => @template.accessible.id},
                                                :chn_planning_templates_attributes =>{
                                                  :backout_plan_attributes =>{:description =>"<div> just update</div>", :attachments_attributes => [{:content => file[:content]}]},
                                                  :change_plan_attributes =>{:description => Faker::Lorem.paragraph},
                                                  :change_reason_attributes =>{:description => Faker::Lorem.paragraph}
                                                  }
                                                  }, 
                  :template_data => {:custom_field => {:"serial_number_#{id}" => "201", :"branch_#{id}" => Faker::Lorem.sentence(word_count: 1),
                                                       :"additional_info_#{id}" => Faker::Lorem.paragraph, 
                                                       :"date_#{id}" => "28 Apr, 2015",:"average_#{id}" => "378.56", 
                                                       :"availability_#{id}" => "1" },
                                    :subject =>@template.template_data[:subject], :status=>@template.template_data[:status], 
                                    :ticket_type=>"Question", :group_id=>"4", 
                                    :responder_id=>"735", :priority=>"1", :tags => "new_tkt",
                                    :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                    :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')}]
                                    },
                  :id => @template.id }
    template = @account.change_templates.find_by(id: @template.id)
    template.should_not be_nil
    template.name.should eql template_name
    template[:template_data][:"serial_number_#{id}"].should eql "201"
    template[:template_data][:"average_#{id}"].should eql "378.56"
  end

  it "should create a new template with multiple groups" do
    templ_name = "Multi-group change template #{SecureRandom.hex(8)}"
    post :create, params: {:itil_form_template => {:name=> templ_name, :description=>Faker::Lorem.sentence(word_count: 2), 
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id, @groups[1].id]}},
                  :template_data => {:custom_field => {},
                                    :subject =>"payment not received", :status=>"2", :ticket_type=>"", :group_id=>"", 
                                    :responder_id=>"", :priority=>"1", :tags => "",
                                    :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                    :attachments => [{:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                                    }
                  }
    flash[:notice].should =~ /The template has been created./
    template = assigns(:item)
    template.should_not be_nil
    template[:template_data][:subject].should eql "payment not received"
    template[:template_data][:status].should eql "2"
    template.accessible.should_not be_nil
    template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    template.accessible.groups.map(&:id).sort == [@groups[0].id, @groups[1].id].sort
    template.attachments.size.should be_eql(1)
  end

  it "should create new change with change template attachment" do
    CloudAdapter::Cdn.disable!
    templ_name = Faker::Name.name
    file_path = "#{Rails.root}/spec/fixtures/files/ff-notification-icon-2x.png"
    file = File.new(file_path)
    attachment = @account.attachments.build({
                 :content => file,
                 })
    attachment.save
    post :create, params: {:itil_form_template => {:name=> 'Copy of #{templ_name}', :description=>Faker::Lorem.sentence(word_count: 2),
                                           :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id, @groups[1].id]},
                                           :chn_planning_templates_attributes =>{
                                               :backout_plan_attributes =>{:description => Faker::Lorem.paragraph,
                                                                           :attachments_attributes => [{:content =>attachment.id}]},
                                               :change_impact_attributes =>{:description => Faker::Lorem.paragraph}
                                           }},
                   :template_data => {:custom_field => {},
                                      :subject =>"payment not received", :status=>"2", :ticket_type=>"", :group_id=>"",
                                      :responder_id=>"", :priority=>"1", :tags => "",
                                      :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                      :attachments => [{:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                   }
    }
    flash[:notice].should =~ /The template has been created./
    template = @account.change_templates.find_by(name: 'Copy of #{templ_name}')
    template.attachments.size.should be_eql(1)
    CloudAdapter::Cdn.enable_for_signups!
  end

  #template access_type ALL_AGENTS AND GROUPS comes under SHARED VIEW
  #template access_type ONLY ME comes under PERSONAL VIEW
  #name duplications will be validated among the templates in the SHARED view.
  it "should not create a new template with existing name in same view" do
    duplicate_name = @all_agents_template.name
    post :create, params: { itil_form_template: { name: duplicate_name, description: Faker::Lorem.sentence(word_count: 2),
                                           accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                  template_data: { custom_field: {},
                                   subject: 'issue in the order', status: '2', ticket_type: '', group_id: '4',
                                   responder_id: '', priority: '1', tags: '',
                                   change_body_attributes: { description: Faker::Lorem.paragraph },
                                   attachments: []
                  }
                  }
    response.body.should =~ /Duplicate template. Title already exists/
  end

  it "should raise error for wrong attachment while creating a new template" do
    CloudAdapter::Cdn.disable!
    templ_name = Faker::Name.name
    file_path = "#{Rails.root}/spec/fixtures/files/ff-notification-icon-2x.png"
    file = File.new(file_path)
    attachment = Account.first.attachments.build({
                 :content => file,
                 })
    attachment.save
    post :create, params: {:itil_form_template => {:name=> 'Error #{templ_name}', :description=>Faker::Lorem.sentence(word_count: 2),
                                           :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id, @groups[1].id]},
                                           :chn_planning_templates_attributes =>{

                                               :backout_plan_attributes =>{:attachments_attributes => [{:content =>attachment.id}]}
                                           }},
                   :template_data => {:custom_field => {},
                                      :subject =>"payment not received", :status=>"2", :ticket_type=>"", :group_id=>"",
                                      :responder_id=>"", :priority=>"1", :tags => "",
                                      :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                      :attachments => [{:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
                   }
    }
    expect(response).not_to be_successful
    CloudAdapter::Cdn.enable_for_signups!
  end

  it "should render the template edit page" do
    get :edit, params: { :id => @pln_template.id }
    response.body.should =~ /#{@pln_template.name}/
    response.body.should =~ /Edit Change Template/
    expect(response).to be_successful
  end

   it "should update the template(all_agents to groups)" do
    id = @account.id
    @all_agents_template.name.should =~ /ch Template - All agents/
    @all_agents_template[:template_data][:"average_#{id}"].should be_nil
    @all_agents_template[:template_data][:"serial_number_#{id}"].should be_nil
    @all_agents_template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    template_name = "#{@all_agents_template.name} updated as groups"
    attachment_count = @all_agents_template.attachments.count
    put :update, params: {:itil_form_template => {:name=> template_name, :description=>@all_agents_template.name, 
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                  :group_ids=>[@groups[2].id, @groups[1].id], :id => @all_agents_template.accessible.id}},
                  :template_data => {:custom_field => {:"serial_number_#{id}" => "201", :"branch_#{id}" => Faker::Lorem.sentence(word_count: 1),
                                                       :"additional_info_#{id}" => Faker::Lorem.paragraph, 
                                                       :"date_#{id}" => "28 Apr, 2015",:"average_#{id}" => "378.56", 
                                                       :"availability_#{id}" => "1" },
                                    :subject =>@all_agents_template.template_data[:subject], :status=>@all_agents_template.template_data[:status], 
                                    :ticket_type=>"Question", :group_id=>"4", 
                                    :responder_id=>"735", :priority=>"1", :tags => "new_tkt",
                                    :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                    :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')}]
                                    },
                  :id => @all_agents_template.id }
    flash[:notice].should =~ /The template has been updated./
    template = @account.change_templates.find_by(id: @all_agents_template.id)
    template.should_not be_nil
    template.name.should eql template_name
    template[:template_data][:"serial_number_#{id}"].should eql "201"
    template[:template_data][:"average_#{id}"].should eql "378.56"
    template.accessible.should_not be_nil
    template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    template.accessible.groups.map(&:id).sort == [@groups[1].id, @groups[2].id].sort
    # template.attachments.first.attachable_type.should be_eql("Helpdesk::TicketTemplate")
    template.attachments.size.should be_eql(attachment_count+1)
  end

  it "should not update template with existing name in same view" do
    id = @account.id
    @all_agents_template.reload
    template_name = @grps_template.name
    put :update, params: {:itil_form_template => {:name=> template_name, :description=>@all_agents_template.name, 
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                  :group_ids=>[@groups[2].id, @groups[1].id]}},
                  :template_data => {:custom_field => {:"serial_number_#{id}" => "52", :"branch_#{id}" => Faker::Lorem.sentence(word_count: 1),
                                                       :"additional_info_#{id}" => Faker::Lorem.paragraph, 
                                                       :"date_#{id}" => "28 Apr, 2015",:"average_#{id}" => "100", 
                                                       :"availability_#{id}" => "1" },
                                    :subject =>@all_agents_template.template_data[:subject], :status=>@all_agents_template.template_data[:status], 
                                    :ticket_type=>"Question", :group_id=>"4", 
                                    :responder_id=>"735", :priority=>"1", :tags => "new_tkt",
                                    :change_body_attributes=>{:description=>Faker::Lorem.paragraph},
                                    :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')}]
                                    },
                  :id => @all_agents_template.id }
    response.body.should =~ /Duplicate template. Title already exists/
    template = @account.change_templates.find_by(id: @all_agents_template.id)
    template.should_not be_nil
    template.name.should_not eql template_name
    template[:template_data][:"serial_number_#{id}"].should_not eql "52"
    template[:template_data][:"average_#{id}"].should_not eql "100"
    template.accessible.should_not be_nil
    template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
  end

  it "should update the template(only_me to all_agents)" do
    id = @account.id
    @user_template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
    template_name = "#{@user_template.name} updated to all_agents"
    put :update, params: {:itil_form_template => {:name=> template_name, :description=>@user_template.name, 
                                                :accessible_attributes => {:access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                                                  :id => @user_template.accessible.id}},
                  :template_data => { :subject =>@user_template.template_data[:subject], :status=>@user_template.template_data[:status], 
                                      :ticket_type=>"Question", :group_id=>"1", 
                                      :responder_id=>"23", :priority=>"3", :tags => "new_tk",
                                      :change_body_attributes=>{:description=>Faker::Lorem.paragraph}
                                    },
                  :id => @user_template.id }
    flash[:notice].should =~ /The template has been updated./
    template = @account.change_templates.find_by(id: @user_template.id)
    template.should_not be_nil
    template.name.should eql template_name
    template[:template_data][:"priority"].should eql "3"
    template.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    template.accessible.user_accesses.should be_empty
  end

  it "should clone a template" do
    @pln_template.reload
    get :clone_template, params: { :id => @pln_template.id }
    response.should render_template "itil/change_templates/clone_template"
    response.body.should =~ /Copy of #{@pln_template.name}/
  end

  it "should delete a template" do
    id = "#{@all_agents_template.id}"
    delete :destroy, params: { :id => id }
    @account.change_templates.find_by(id: id).should be_nil
  end

  it "should_not return response for #accessible_templates" do
    @account.change_templates.reload.destroy_all
    get :accessible_templates, format: :json
    json_response["all_acc_templates"].should be_empty
  end

  # Search template api equire Elastic Search. 
  # there are many issues in consistency between data in ES and SQL.
  #  So not writing test cases judt to check if response is successful
  it "should return response for #search_templates" do
    change_template = nil
    Sidekiq::Testing.inline! do
      change_template = create_chn_template({:name => Faker::Name.name,:account_id => @account.id,:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
    end
    @account.change_templates.reload
    get :search_templates, params: { search_string: change_template.name.split(" ")[0] }, format: :json
    expect(response).to be_successful
  end

  it "should_not return response for #search_templates" do
    get :search_templates, params: { search_string: Faker::Name.name }, format: :json
    json_response["all_acc_templates"].should be_empty
  end

end