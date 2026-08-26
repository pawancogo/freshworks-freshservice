# frozen_string_literal: true
module WorkspaceHelper
  def create_workspaces(options = {})
    workspace = @account.workspaces.new({
                                          name: options[:name] || Faker::Lorem.sentence(word_count: 10),
                                          state: options[:state] || Workspace::WORKSPACE_STATE[:active],
                                          template_type: options[:template_type] || Workspace::TEMPLATE_TYPE.except(:global).values.sample,
                                          primary: options[:primary] || false,
    display_id: options[:display_id] || FactoryBot.generate(:workspace_helper_display_id) })
    workspace.save
    if Account.current.workspaces.length > 2
      with_thread_account_restored(@account) do
        ensure_account_has_additional_settings!(@account)
        update_account_additional_settings(false, @account)
      end
    end
    workspace
  end

  def create_itsm_workspaces(options = {})
    workspace = @account.itsm_workspaces.new({
                                          name: options[:name] || Faker::Lorem.sentence(word_count: 10),
                                          state: options[:state] || Workspace::WORKSPACE_STATE[:active],
                                          template_type: options[:template_type] || Workspace::TEMPLATE_TYPE.except(:global).values.sample,
                                          primary: options[:primary] || false,
                                          display_id: options[:display_id] || FactoryBot.generate(:workspace_helper_display_id) })
    workspace.save
    if Account.current.workspaces.length > 2
      with_thread_account_restored(@account) do
        ensure_account_has_additional_settings!(@account)
        update_account_additional_settings(false, @account)
      end
    end
    workspace
  end

  def with_thread_account_restored(account)
    previous = Thread.current[:account]
    account.make_current
    yield
  ensure
    previous ? previous.make_current : Account.reset_current_account
  end

  def ensure_account_has_additional_settings!(account)
    account.clear_account_additional_settings_from_cache
    account.reload
    return if account.account_additional_settings.present?

    account.create_account_additional_settings!(additional_settings: {})
    account.clear_account_additional_settings_from_cache
  end

  def create_ticket_field_mapping(acc_id, options = {})
    Helpdesk::TicketFieldWsMapping.where(workspace_id: options[:workspace_id]).delete_all
    ticket_default_workspace_populate(acc_id, options)
    ticket_fields = Helpdesk::TicketField.where(account_id: acc_id, workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, options[:workspace_id]], deleted: false).order(:id)
    ticket_fields.each_with_index do |field, indx|
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: indx.to_i + 1, field_id: field.id, workspace_id: options[:workspace_id])
      Helpdesk::TicketFieldWsMapping.create(position: indx.to_i + 1, field_id: field.id, workspace_id: options[:workspace_id]) unless mapping
    end
  end

  def create_ws_with_ticket_field_mapping(options = {})
    ws_entry = create_workspaces(options)
    ws_pm = PriorityMatrix.first.dup
    ws_pm.workspace_id = ws_entry.display_id
    ws_pm.save
    create_ticket_field_mapping(@account.id, { workspace_id: ws_entry.display_id })
    ws_entry
  end

  def ticket_default_workspace_populate(acc_id, options = {})
    Helpdesk::TicketField.where(account_id: acc_id).each do |field|
      next unless field.is_default_field?
      field.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      field.save
    end
  end

  def create_pcr_field_mapping(acc_id, options = {})
    pcr_default_workspace_populate(acc_id, options)
    fields = Itil::CustomFormField.where(account_id: acc_id, workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, options[:workspace_id]], deleted: false, type: options[:type]).order(:id)
    fields.each_with_index do |field, indx|
      mapping = Itil::CustomFormFieldWsMapping.find_by(field_id: field.id, workspace_id: options[:workspace_id])
      Itil::CustomFormFieldWsMapping.create(position: indx.to_i + 1, field_id: field.id, workspace_id: options[:workspace_id]) unless mapping
    end
  end

  def pcr_default_workspace_populate(acc_id, options = {})
    Itil::CustomFormField.where(account_id: acc_id, type: options[:type]).each do |field|
      next unless field.is_default_field?
      field.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      field.save
    end
  end

  def seed_workspace_field(acc_id, options = {})
    field = Account.current.safe_send("#{options[:type]}_fields").new(
      name: 'workspace_id',
      label: 'Workspace',
      description: 'Default Workspace',
      field_type: 'default_workspace',
      required: true,
      required_for_closure: true,
      choices: [],
      position: 0,
      field_options: {'meta' => {visible_in_portal: true}}
      )
    field.workspace_id = nil
    field.save!
    field
  end

  def formated_date(date_time, options = {})
    default_options = {
      format: :short_day_with_time,
      include_year: false,
      translate: true
    }
    options = default_options.merge(options)
    time_format = Account.current.date_type(options[:format])
    unless options[:include_year]
      time_format = time_format.gsub(/,\s.\b[%Yy]\b/, '') if date_time.year == Time.zone.now.year
    end
    options[:translate] ? (I18n.l date_time , format: time_format) : (date_time.strftime(time_format))
  end

  def create_workspace_with_admin
    workspace = Account.current.workspaces.create!(name: 'Workspace', state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    ws_admin_user_ids = Account.current.account_managers.map(&:id)
    workspace.add_agent(ws_admin_user_ids, true, Workspace::TEMPLATE_TYPE[:it])
  end

  def build_client(workspace)
    client = @account.clients.find_by(display_id: workspace.display_id)
    meta_data = {
      primary_contact: {
        first_name: 'John',
        last_name: 'Doe',
        email: 'john.doe@gmail.com',
        phone: '911111111'
      }
    }
    location_attributes = { name: Faker::Name.name }
    strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: client.display_id, meta_data: meta_data, location_attributes: location_attributes)
    strategy.save!
    client.cf_custom_boolean = true
    client
  end
end
