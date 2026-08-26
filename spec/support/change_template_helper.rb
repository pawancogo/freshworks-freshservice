module ChangeTemplateHelper

  def create_sample_chn_templates
    @groups = []
    3.times { @groups << create_group(@account) }
    @all_agents_template = create_chn_template({:name => "ch Template - All agents",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]},
      :itil_planning_section =>{
        :change_impact => { :description_html => Faker::Lorem.paragraph},
        :change_reason => { :description_html => Faker::Lorem.paragraph}},
        :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/attachment.txt','string')},
                          {:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]})
    @user_template = create_personal_template(@agent.id)
    @grps_template = create_chn_template({:name => "ch Template - Multiple Groups",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id]}})
    @pln_template = create_chn_template({:name => "ch Template - Multiple Group",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id]},
      :itil_planning_section =>{
        :change_impact => { :description_html => Faker::Lorem.paragraph }, 
        :change_reason => { :description_html => Faker::Lorem.paragraph}},
        :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/attachment.txt','string')},
                          {:resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary)}] })
  end

  def create_chn_template options
    chn_template = FactoryBot.build(:change_templates, :name=>"#{options[:name]}-#{Time.zone.now.to_i}", :description=>Faker::Lorem.sentence(word_count: 2),
                          :template_data => {:subject=>"sample tkt", :status=>"2", :priority=>"1"},
                          :account_id=>options[:account_id])
    (options[:attachments] || []).each do |att|
      chn_template.attachments.build(:content => att[:resource],:description => Faker::Lorem.characters(number: 10),:account_id => chn_template.account_id)
    end

    (options[:itil_planning_section] || []).each do |key, value|
      sec_template = chn_template.chn_planning_templates.build(name: key.to_s)
      sec_template.data_description_html = value.delete(:description_html)
      (options[:itil_planning_section][:attachments] || []).each do |att|
        sec_template.attachments.build(:content => att[:resource],:description => Faker::Lorem.characters(number: 10),:account_id => sec_template.account_id)
      end
    end
    chn_template[:workspace_id] = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    chn_template.save(:validate => false)
    accessible = chn_template.create_accessible(:access_type => options[:accessible_attributes][:access_type])
    if (options[:accessible_attributes][:access_type] == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups])
      accessible.create_group_accesses(options[:accessible_attributes][:group_ids])
    elsif (options[:accessible_attributes][:access_type] == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users])
      accessible.create_user_accesses(options[:accessible_attributes][:user_ids])
    end
    chn_template.update_es_index
    chn_template
  end

  def create_personal_template agent_id
    create_chn_template({:name => " ch Template - Only Me",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[agent_id]}})
  end

end