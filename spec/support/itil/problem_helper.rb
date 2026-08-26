module Itil::ProblemHelper
  include Cache::Memcache::Itil::CustomField
 
    def create_problem(params = {}, group = nil)
      Account.current.clear_workspaces_from_cache
      Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
        unless requester_id
            user = add_new_user(@account, skip_user_activation_email: true)
            requester_id = user.id
        end
        subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
        account_id =  group ? group.account_id : @account.id
        test_problem = FactoryBot.build(:itil_problem, :status => params[:status] || 1,
                                         display_id: params[:display_id],
                                         requester_id: requester_id,
                                         subject: subject,
                                         account_id: account_id,
                                         change_id: params[:change_id],
                                         owner_id: params[:owner_id],
                                         known_error: params[:known_error],
                                         planned_start_date: params[:planned_start_date],
                                         planned_end_date: params[:planned_end_date],
                                         planned_effort: params[:planned_effort],
                                         sync_wlm: params[:sync_wlm],
                                         workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
                                         priority: params[:priority] || 1
        )
        test_problem.build_problem_body(description: params[:description] || Faker::Lorem.paragraph)
        test_problem.problem_body_attributes = { description_html: test_problem.description }
        if params[:attachments]
            test_problem.attachments.build(:content => params[:attachments][:resource], 
            :description => params[:attachments][:description], 
            :account_id => test_problem.account_id)
        end
        test_problem.group_id = group ? group.id : nil
        test_problem.workspace_id = params[:workspace_id] || ((Workspace.current && !Workspace.current.global?) ? Workspace.current.display_id : Workspace.primary_workspace_display_id)
        test_problem.save!
        Account.current.clear_workspaces_from_cache
        Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        test_problem
    end

    def create_problem_time_entry(params = {}, test_problem = nil)
        problem = test_problem.blank? ? create_problem : test_problem
        time_sheet = FactoryBot.build(:itil_time_sheet, user_id: params[:agent_id] || @agent.id,
                                       workable_id: problem.id,
                                       workable_type: send("problem").class.name,
                                       account_id: @account.id,
                                       billable: params[:billable] || 1,
                                       timer_running: params[:timer_running] || false,
                                       note: Faker::Lorem.sentence(word_count: 3))
        time_sheet.save
        time_sheet
    end

    def time_sheet_params
    {
      executed_at: 89.days.ago.iso8601,
      agent_id: @agent.id,
      billable: true,
      timer_running: true,
      note: Faker::Lorem.paragraph
    }
  end

    def problem_params(params = {})
        {
            email: params[:email] || Faker::Internet.email,
            requester_id: "",
            subject: params[:subject] || "New Problem #{(Time.zone.now.to_f * 1000).to_i}",
            status: params[:status] || "2",
            priority: "1",
            group_id: "",
            department_id: params[:department_id],
            workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
            problem_body_attributes: {"description_html" => "<p>Testing</p>"}
        }
    end

    def formated_date(date_time, options={})
        return "--" if date_time.nil?
        default_options = {
            :format => :short_day_with_time,
            :include_year => false,
            :translation => true
        }
        options = default_options.merge(options)
        time_format = (@account.date_type(options[:format]) if @account) || "%a, %-d %b, %Y %l:%M %p"
        unless options[:include_year]
            time_format = time_format.gsub(/,\s.\b[%Yy]\b/, "") if (date_time.year == Time.now.year)
        end
        final_date = options[:translation] ? (I18n.l date_time , :format => time_format) : (date_time.strftime(time_format))
    end
  
    def update_problem_state params     
        problem_state = params[:problem].problem_state
        problem_state.assigned_at = params[:assigned_at] if params[:assigned_at]
        problem_state.change_requested_at = params[:change_requested_at] if params[:change_requested_at]
        problem_state.reopened_at = params[:reopened_at] if params[:reopened_at]
        problem_state.closed_at = params[:closed_at] if params[:closed_at]
        problem_state.save
    end

    def generate_problem_cause(params = {})
        problem_cause = params.build_problem_cause(problem_id: params[:problem_id],
                                                   account_id: params[:account_id],
                                                   user_id: @agent.id,
                                                   description: Faker::Lorem.sentence,
                                                   created_at: Time.zone.now.to_f,
                                                   updated_at: Time.zone.now.to_f)
        problem_cause.save
        problem_cause
    end

    def generate_problem_impact(params = {})
        problem_impact = params.build_problem_impact(problem_id: params[:problem_id],
                                                     account_id: params[:account_id],
                                                     user_id: @agent.id,
                                                     description: Faker::Lorem.sentence,
                                                     created_at: Time.zone.now.to_f,
                                                     updated_at: Time.zone.now.to_f)
        problem_impact.save
        problem_impact
    end

    def generate_problem_symptoms(params = {})
        problem_symptoms = params.build_problem_symptom(problem_id: params[:problem_id],
                                                        account_id: params[:account_id],
                                                        user_id: @agent.id,
                                                        description: Faker::Lorem.sentence,
                                                        created_at: Time.zone.now.to_f,
                                                        updated_at: Time.zone.now.to_f)
        problem_symptoms.save
        problem_symptoms
    end

    def make_problem_field_required(field_type, required)
        @account.problem_fields.find_by(field_type: field_type).update(required: required)
        @account.clear_problem_fields_from_cache
    end

    def make_problem_field_required_for_closure(field_type, required)
        @account.problem_fields.find_by(field_type: field_type).update(required_for_closure: required)
        @account.clear_problem_fields_from_cache
    end

    def update_problem_params_hash(params = {})
        subject = Faker::Lorem.words(number: 10).join(' ')
        description = Faker::Lorem.paragraph
        @update_group ||= create_group_with_agents(@account, agent_list: [params[:agent_id] || user.id], workspace_id: (params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id))
        params_hash = { description: description, subject: subject, priority: 1,
                        agent_id: params[:agent_id] || user.id, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, group_id: @update_group.id, department_id: department.id,
                        category: 'Hardware', sub_category: 'Computer', item_category: 'Mac' }
        params_hash
    end

  def problem_associations_count(item)
    associations_count = 0
    assoc_modules = []
    associations_count += item.list_incidents.visible.size
    assoc_modules << 'ticket' if associations_count > 0
    if current_account.ticket_archival?
        count = item.archived_tickets.exclude_archived_ws.size
        associations_count += count
        assoc_modules << 'archived_ticket' if count > 0
    end
    change_count = Array(item.list_changes).size
    if change_count > 0
        associations_count += change_count
        assoc_modules << 'change'
    end
    return associations_count, assoc_modules
  end

  def export_params_constructor
    export_params = {
      data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
      state_filter: 'created_at',
      date_filter: '30',
      start_date: '',
      end_date: '',
      export_fields: {
        display_id: 'Problem Id', subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', impact_name: 'Impact',
        department_name: 'Department', requester_info: 'Requester', owner: 'Agent Name', group_name: 'Group', created_at: 'Created Time', due_by: 'Due by Time',
        closed_at: 'Closed Time', updated_at: 'Last Updated Time', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item',
        analysis__problem_symptom: 'Analysis - Symptoms', analysis__problem_cause: 'Analysis - Root Cause', analysis__problem_impact: 'Analysis - Impact'
      },
      custom_fields: {}
    }
    export_params
  end

  def problem_ticket_associations_pattern(tickets: [], requesters: [])
    results = {}
    results[:tickets] = tickets.map do |ticket|
        associated_ticket_pattern(ticket)
    end
    results[:requesters] = requesters.uniq.map do |requester|
        {}.tap do |result|
            result[:id] = requester.id
            result[:name] = requester.name
            result[:email] = requester.email
        end
    end
    results
  end

  def associated_ticket_pattern(ticket)
    api_ticket_association_pattern(ticket).tap do |result|
      result[:requester_id] = ticket.requester_id
      result[:ticket_type] = ticket.ticket_type
      result[:due_by] = ticket.due_by
      result[:priority] = ticket.priority
      result[:priority_name] = ticket.priority_name
      result[:created_at] = ticket.created_at
      if ticket.archive_ticket?
        result[:archived] = true
      else
        result[:permissions] = { can_detach_association: current_user.has_ticket_permission?(ticket) }
      end
    end
  end

  def api_ticket_association_pattern(ticket)
    {}.tap do |result|
      result[:id] = ticket.display_id
      result[:human_display_id] = ticket.human_display_id
      result[:subject] = ticket.subject
      result[:status] = ticket.status
      result[:status_name] = ticket.status_name
      result[:workspace_id] = ticket.workspace_id
    end
  end

  def create_problem_date_field(workspace_id = nil, options = {})
    field_alias = Faker::Lorem.characters(number: 7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_date']}#{field_alias}_#{@account.id}"
    custom_field = FactoryBot.build(:itil_problem_field.to_sym, label: Faker::Lorem.characters(number: 30), active: true,
                                     description: Faker::Lorem.sentence(word_count: 2), type: 'Itil::ProblemField', name: field_name,
                                     field_type: 'custom_date', account_id: Account.current.id)
    custom_field.workspace_id = workspace_id if workspace_id.present?
    custom_field.required = options[:required] if options[:required]
    custom_field.save
    custom_field
  end

  def create_problem_text_field(workspace_id = nil, options = {})
    field_alias = Faker::Lorem.characters(number: 7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_text']}#{field_alias}_#{@account.id}"
    custom_field = FactoryBot.build(:itil_problem_field.to_sym, label: Faker::Lorem.characters(number: 30), active: true,
                                     description: Faker::Lorem.sentence(word_count: 2), type: 'Itil::ProblemField', name: field_name,
                                     field_type: 'custom_text', account_id: Account.current.id)
    custom_field.workspace_id = workspace_id if workspace_id.present?
    custom_field.required = options[:required] if options[:required]
    custom_field.save
    clear_problem_fields_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::ProblemField", workspace_id: Workspace.current.display_id)
    custom_field
  end
end
