# frozen_string_literal: false

require 'webmock'
include WebMock::API
WebMock.enable!

module SandboxHelper
  include Sandbox::TableInfo
  include Sandbox::HelperMethods
  include FreshdeskCore::Model
  include Sandbox::Handler::DiffDecorator

  MODEL_LIST = TABLE_ORDER.collect { |k, v| (v.nil? ? k : [k] << (Sandbox::Helper::SyncHelper.dependency_keys(v, k))) }.flatten
  MODEL_LIST_WITHOUT_DEPENDENCIES = TABLE_ORDER.collect { |k, _v| k }
  # temporary ignore list helper module needs to be included for each model in list
  CREATE_MODEL_IGNORE_LIST = ['AccountAdditionalSettings', 'Features::Feature', 'Survey', 'ContactForm', 'ContactField', 'Cmdb::Location',
    'DayPassConfig', 'ScoreboardLevel', 'Helpdesk::Section', 'Helpdesk::SectionField', 'FlexifieldDef',
    'Helpdesk::SectionPicklistValueMapping', 'Itil::SharedPicklistValue']
  CREATE_MODEL_LIST = TABLE_ORDER.collect { |k, _v| k } - CREATE_MODEL_IGNORE_LIST
  CREATE_CONFLICT_MODEL_LIST = %w(User Group Workflow::WfBase service_catalog cab Itil::ProductVendor)
  SYNC_ERROR_MODULES = %w(Workflow::WfBase StateMachine::StateFlow)
  METHODS = [:added, :modified, :deleted]
  CONFLICT_SOURCE = %w(production sandbox)

  # rubocop:disable Metrics/MethodLength
  # rubocop:disable Metrics/AbcSize
  def create_sandbox
    begin
      pendging_migration
      Sharding.select_shard_of(@account.id) do
        @account.make_current
        if !@account.sandbox_v2?
          populate_prod_data
          domain_mapping_entry = DomainMapping.find_by(domain: 'localhost-fs-sandbox.freshgenie.com')
          shard_mapping = domain_mapping_entry.shard if domain_mapping_entry.present?
          shard_mapping.destroy if shard_mapping.present?
          Config.destroy_sandbox_config!
        end
        Sandbox::CreateSandboxWorker.clear
        user = @account.users.where(email: Helpdesk::EMAIL[:sample_email]).last
        workspace_id = @workspace.try(:display_id)
        sandbox_account_id = nil
        sandbox_account_id = @account.sandbox_account_id if@sb_acc_available

        create_sandbox_job(@account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:account_creation], workspace_id)
        allow_any_instance_of(Account).to receive(:prod_account_id).and_return(@account.id)
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
        allow_any_instance_of(ContactFieldData).to receive(:filter_req_gp_events).and_return(true)
        allow_any_instance_of(Catalog::Item).to receive(:include_fields).and_return(true)
        allow_any_instance_of(Catalog::Item).to receive(:prepare_form_json).and_return({})
        create_args = {
          account_id: @account.id,
          current_user_id: user.id,
          domain_name: "#{@account.domain}-fs-sandbox",
          sb_acc_available: @sb_acc_available
        }
        create_args.merge!({ws_display_id: @workspace.display_id})
        Sandbox::CreateSandboxWorker.new.perform(create_args)
        @account.make_current
      end
    rescue => e
      puts "create_sandbox ::: Exception occurred #{e.message}"
      {'error' => e}
    end
  end

  # rubocop:disable Metrics/MethodLength
  # rubocop:disable Metrics/AbcSize
  def pendging_migration
    Sharding.select_sandbox_shard do
      begin
        delete_table_sql = 'DELETE FROM department_forms;'
        ActiveRecord::Base.connection.execute(delete_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        delete_table_sql = 'DELETE FROM service_forms;'
        ActiveRecord::Base.connection.execute(delete_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = 'ALTER TABLE cmdb_locations ADD email varchar(255), ADD contact_name varchar(255), ADD phone varchar(50);'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        itil_shared_picklist_values = 'ALTER TABLE itil_shared_picklist_values ADD COLUMN display_id mediumint, add unique index itil_shared_picklist_values_on_account_id_display_id(account_id, display_id);'
        ActiveRecord::Base.connection.execute(itil_shared_picklist_values)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        helpdesk_picklist_values = 'ALTER TABLE helpdesk_picklist_values ADD COLUMN display_id mediumint, add unique index helpdesk_picklist_values_on_account_id_display_id(account_id, display_id);'
        ActiveRecord::Base.connection.execute(helpdesk_picklist_values)
       rescue => e
         puts "Exception occurred #{e.message}"
      end
      begin
        itil_picklist_values = 'ALTER TABLE itil_picklist_values ADD COLUMN display_id mediumint, add unique index itil_picklist_values_on_account_id_display_id(account_id, display_id);'
        ActiveRecord::Base.connection.execute(itil_picklist_values)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_query = 'ALTER TABLE contact_field_choices ADD COLUMN display_id mediumint, add unique index idx_cf_choices_on_account_id_and_display_id(account_id, display_id);'
        ActiveRecord::Base.connection.execute(alter_query)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql1 = 'ALTER TABLE catalog_items ADD COLUMN agent_group_visibility tinyint default 1;'
        ActiveRecord::Base.connection.execute(alter_table_sql1)
        alter_table_sql2 = 'ALTER TABLE catalog_group_visibilities ADD COLUMN group_type tinyint default 1 NOT NULL;'
        ActiveRecord::Base.connection.execute(alter_table_sql2)
        alter_table_sql3 = 'ALTER TABLE catalog_categories ADD COLUMN agent_group_visibility tinyint default 1;'
        ActiveRecord::Base.connection.execute(alter_table_sql3)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = 'ALTER TABLE itil_vendors
                       ADD contact_name varchar(255),
                       ADD email varchar(255),
                       ADD phone varchar(50),
                       ADD mobile varchar(50);'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = "ALTER TABLE `groups` ADD restricted boolean NOT NULL DEFAULT 0 COMMENT 'Specifies if this group is a secret group or not'"
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end

      begin
       alter_table_sql = 'ALTER TABLE business_calendars
                       ADD COLUMN condition_data TEXT,
                       ADD COLUMN position SMALLINT UNSIGNED,
                       ADD INDEX index_business_calendars_on_position (`account_id`, `position`);'
       ActiveRecord::Base.connection.execute(alter_table_sql)
     rescue => e
       puts "Exception occurred #{e.message}"
     end

      begin
        alter_table_sql = 'ALTER TABLE surveys
                           ADD COLUMN position SMALLINT UNSIGNED,
                           ADD INDEX index_surveys_on_position (`account_id`, `position`);'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end

      begin
        alter_table_sql = 'ALTER TABLE survey_questions ADD COLUMN question_properties SMALLINT UNSIGNED'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end

      begin
        alter_table_sql = 'ALTER TABLE survey_question_choices ADD COLUMN emoticon SMALLINT UNSIGNED default NULL'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end

      begin
        alter_table_sql = 'ALTER TABLE agent_groups ADD leader boolean NOT NULL DEFAULT 0'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_query = 'ALTER TABLE cmdb_ci_relationships ADD COLUMN deleted BOOLEAN DEFAULT false;'
        ActiveRecord::Base.connection.execute(alter_query)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_query = 'ALTER TABLE business_calendars ADD COLUMN deleted BOOLEAN DEFAULT false;'
        ActiveRecord::Base.connection.execute(alter_query)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_query = 'ALTER TABLE `groups` ADD COLUMN ocs_schedule_id BIGINT default null;'
        ActiveRecord::Base.connection.execute(alter_query)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_query = 'ALTER TABLE users ADD vip_user BOOLEAN default 0;'
        ActiveRecord::Base.connection.execute(alter_query)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = 'ALTER TABLE `groups` ADD approval_required boolean NOT NULL DEFAULT 0'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = 'ALTER TABLE `groups` ADD COLUMN business_function varchar(255) default null'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        create_table_sql = 'CREATE TABLE `approval_module_mappings` (
                            `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
                            `account_id` bigint(20) NOT NULL,
                            `actionable_method` int(11) NOT NULL,
                            `actionable_type` varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
                            `actionable_id` bigint(20) DEFAULT NULL,
                            `actionable_data` bigint(20) DEFAULT NULL,
                            `approval_status` tinyint(4) DEFAULT NULL,
                            `created_at` datetime DEFAULT NULL,
                            `updated_at` datetime DEFAULT NULL,
                            PRIMARY KEY (`id`),
                            KEY `index_approval_module_mappings_on_account_actionable` (`account_id`,`actionable_id`,`actionable_type`)
                          ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
        ActiveRecord::Base.connection.execute(create_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
      begin
        alter_table_sql = 'ALTER TABLE sandbox_jobs
        ADD COLUMN workspace_id bigint(20) DEFAULT NULL,
        ADD INDEX index_sandbox_jobs_on_workspace_id_account_id (`workspace_id`, `account_id`);'
        ActiveRecord::Base.connection.execute(alter_table_sql)
      rescue => e
        puts "Exception occurred #{e.message}"
      end
    end
  end

  def populate_prod_data
    ticket = @account.tickets.last
    tag2 = ticket.tags.create(name: "TagB - #{Faker::Name.name}", account_id: @account.id)
    tag3 = ticket.tags.create(name: "TagC - #{Faker::Name.name}", account_id: @account.id)
    2.times do
      workflow = create_workflow({account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      params = {event_label: 'priority is changed', node_label: 'Set urgency as high', event: {"name":'priority', "from":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], "to":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
      update_workflow(workflow, params)
    end
    workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'does_not_include', "#{tag2.name}", Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
    create_consolidated_workflow(workflow_hash)
    workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'does_not_include', "#{tag3.name}", Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
    create_consolidated_workflow(workflow_hash)
    create_workflow_with_lookup
    if Account.current.department_forms.size < 1
      field_params = [
        {label: 'Department Name'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'name'.freeze, required: true},
        {label: 'Description'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, name: 'description'.freeze},
        {label: 'Department Head'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'head_name'.freeze},
        {label: 'Prime User'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true , name: 'prime_user_name'.freeze}
      ]
      field_params.each do |field_param|
        field_param.merge!({id: SecureRandom.hex(18)})
      end
      department_form = Account.current.department_forms.new(name: 'Default Department Form'.freeze, fields: field_params)
      department_form.save!
    end
    create_state_flow(3, Account.current)
  end

  def create_workflow_with_lookup
    category = create_service_category
    item = create_service_item_with_agent_lookup_fields(category.id)
    email_to_value = {}
    email_to_value['user'] = [current_account.users.last.id&.to_s]
    email_to_value['rg_list'] = []
    email_to_value['sr_lookup_fields'] = { item.id.to_s => [{ 'name' => item.name, 'value' => item.fields.first.name }] }
    workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            {
                wf_node: 20001,
                data: { any: [ { evaluate_on: 'ticket', name: 'requested_catalog_items', operator: 'includes_any', value: item.id.to_s,
                                 subconditions: { item.id.to_s => [ { name: item.fields.first.name, operator: 'includes', value: '12', field_type: 'custom_lookup_bigint', getter: 'multi_select_field', data_source: 'all_users' } ] }
                                 } ] },
                label: Faker::Lorem.sentence(word_count: 1)
              },
              {
                wf_node: 40001,
                data: { target: 'ticket', actions: [{ name: 'send_email_to', email_to: email_to_value, email_subject: '', email_body: '<p></p>\n'}]},
                label: Faker::Lorem.sentence(word_count: 1)
              }
          ]
        }]
      }
    create_consolidated_workflow(workflow_hash)
  end

  def create_sandbox_job(master_account_id, sandbox_account_id, job_type, workspace_id = nil)
    sandbox_job = SandboxJob.new({
       job_type: job_type,
       status: SandboxJob::STATUSES[:in_progress],
       sandbox_account_id: sandbox_account_id
     })
    sandbox_job.account_id = master_account_id
    sandbox_job.workspace_id = workspace_id if workspace_id.present?
    sandbox_job.additional_data[:progress] = 0 if SandboxJob::JOB_TYPES_BY_TOKEN[job_type].in?(SandboxJob::JOBS_WITH_PROGRESS)
    sandbox_job.save!
    sandbox_job
  end

  def search_sandbox_job(prod_account_id, sandbox_account_id, job_type, status, workspace_id = nil)
    if workspace_id.present? && sandbox_account_id.present?
      SandboxJob.where(job_type: job_type, sandbox_account_id: sandbox_account_id, status: status, account_id: prod_account_id, workspace_id: workspace_id )
    elsif workspace_id.present?
      SandboxJob.where(job_type: job_type, status: status, account_id: prod_account_id, workspace_id: workspace_id )
    elsif sandbox_account_id.present?
      SandboxJob.where(job_type: job_type, sandbox_account_id: sandbox_account_id, status: status, account_id: prod_account_id )
    else
      SandboxJob.where(job_type: job_type, status: status, account_id: prod_account_id )
    end
  end

  def create_sample_data_sandbox
    created_data = {}
    CREATE_MODEL_LIST.each do |model|
      model_data = send("#{model.to_s.demodulize.downcase}_data") if respond_to?("#{model.to_s.demodulize.downcase}_data")
      if model_data.present?
        model_data[:agent].store(:added, created_data[:agent][:added]) if model.eql?('Agent')
        created_data.merge!(model_data)
      end
    end
    created_data.deep_symbolize_keys!
  end

  def resolve_conflict_data
    conflict_hash = {'production' => [], 'sandbox' => []}
    CREATE_CONFLICT_MODEL_LIST.each do |model|
      sync_source = CONFLICT_SOURCE.sample
      conflict_hash[sync_source] << send("#{model.to_s.demodulize.downcase}_conflict_hash") if respond_to?("#{model.to_s.demodulize.downcase}_conflict_hash")
      conflict_hash[sync_source].flatten!
    end
    SYNC_ERROR_MODULES.each do |model|
      sync_hash = send("#{model.to_s.demodulize.downcase}_sync_error_hash") if respond_to?("#{model.to_s.demodulize.downcase}_sync_error_hash")
      conflict_hash['production'] << sync_hash[:production]
      conflict_hash['sandbox'] << sync_hash[:sandbox]
      conflict_hash['sandbox'].flatten!
      conflict_hash['production'].flatten!
    end
    return conflict_hash
  end

  def sync_error_data
    SYNC_ERROR_MODULES.each do |model|
      send("#{model.to_s.demodulize.downcase}_sync_error_data") if respond_to?("#{model.to_s.demodulize.downcase}_conflict_data")
    end
  end

  def create_sample_conflict_data
    CREATE_CONFLICT_MODEL_LIST.each do |model|
      send("#{model.to_s.demodulize.downcase}_conflict_data") if respond_to?("#{model.to_s.demodulize.downcase}_conflict_data")
    end
  end

  # rubocop:disable Security/YAMLLoad
  def generate_diff(sandbox_account_id)
    begin
      sandbox_account = nil
      allow_any_instance_of(Catalog::Item).to receive(:include_fields).and_return(true)
      allow_any_instance_of(DepartmentForm).to receive(:include_fields).and_return(true)
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      allow_any_instance_of(Itil::Department).to receive(:save).and_return(true)
      allow_any_instance_of(Itil::Department).to receive(:reload).and_return(true)
      types = SandboxJob::JOB_TYPES
      job_types = [types[:data_to_file_prod], types[:data_to_file_sandbox], types[:diff_calculation]]
      job_types.each do |job_type|
        create_sandbox_job(@account.id, sandbox_account_id, job_type)
      end
      Sandbox::DiffWorker.clear
      diff_data = {}
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(sandbox_account_id)
      allow_any_instance_of(Account).to receive(:is_prod?).and_return(true)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      Sandbox::DiffWorker.new.perform({account_id: @account.id})
      allow_any_instance_of(Account).to receive(:prod_account_id).and_return(@account.id)
      allow_any_instance_of(Account).to receive(:is_prod?).and_return(false)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      Sharding.select_shard_of(sandbox_account_id) do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        ContactForm.create({active: 1})
        diff_data = create_sample_data_sandbox
        Sandbox::DiffWorker.new.perform({account_id: sandbox_account_id})
      end
      @account.make_current
      diff_path = "tmp/sandbox/#{@account.id}/diff_#{@account.id}_#{sandbox_account_id}.yml"
      diff = CloudAdapter::Storage.read(diff_path, S3_CONFIG[:bucket])
      diff = YAML.load(diff)
      diff['helpdesk/tag'] = diff_data[:'helpdesk/tag']
      diff['itil/requester_group'] = diff_data[:'itil/requester_group']
      clean_up_unwanted_changes(diff)
      CloudAdapter::Storage.store(diff_path, diff.to_yaml, S3_CONFIG[:bucket])
    rescue => e
      {'error' => e}
    end
  end

  def generate_diff_with_conflict(sandbox_account_id)
    begin
      sandbox_account = nil
      allow_any_instance_of(Catalog::Item).to receive(:include_fields).and_return(true)
      allow_any_instance_of(DepartmentForm).to receive(:include_fields).and_return(true)
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      allow_any_instance_of(Itil::Department).to receive(:save).and_return(true)
      allow_any_instance_of(Itil::Department).to receive(:reload).and_return(true)
      types = SandboxJob::JOB_TYPES
      job_types = [types[:data_to_file_prod], types[:data_to_file_sandbox], types[:diff_calculation]]
      job_types.each do |job_type|
        create_sandbox_job(@account.id, sandbox_account_id, job_type)
      end
      Sandbox::DiffWorker.clear
      create_sample_conflict_data
      sync_error_data
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(sandbox_account_id)
      allow_any_instance_of(Account).to receive(:is_prod?).and_return(true)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      Sandbox::DiffWorker.new.perform({account_id: @account.id})
      allow_any_instance_of(Account).to receive(:prod_account_id).and_return(@account.id)
      allow_any_instance_of(Account).to receive(:is_prod?).and_return(false)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      ContactForm.create({active: 1})
      Sharding.select_shard_of(sandbox_account_id) do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        ContactForm.create({active: 1})
        create_sample_conflict_data
        sync_error_data
        Sandbox::DiffWorker.new.perform({account_id: sandbox_account_id})
      end
      @account.make_current
      diff_path = "tmp/sandbox/#{@account.id}/diff_#{@account.id}_#{sandbox_account_id}.yml"
      diff = CloudAdapter::Storage.read(diff_path, S3_CONFIG[:bucket])
      diff = YAML.load(diff)
      puts(diff)
      clean_up_unwanted_changes(diff)
      CloudAdapter::Storage.store(diff_path, diff.to_yaml, S3_CONFIG[:bucket])
    rescue => e
      {'error' => e}
    end
  end
end
