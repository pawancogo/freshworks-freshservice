# frozen_string_literal: true
module ClientHelper
  def create_client(account = nil, **params)
    client = create_raw_client(account, **params)
    stub_client_dependencies(client)
    client
  end

  def create_raw_client(account = nil, **params)
    account ||= Account.current

    build_and_save_client(account, params)
  end

  def build_and_save_client(account, params)
    client = account.clients.new(client_attributes(params))
    ensure_workspace_strategy!(client)
    apply_primary_contact!(client)
    apply_workspace_strategy!(client)

    client.save!
    client
  end

  def client_attributes(params)
    {
      name: params[:name] || Faker::Name.name,
      state: params[:state] || Workspace::WORKSPACE_STATE[:active],
      primary: params.key?(:primary) ? params[:primary] : false,
      support_portal_id: params[:support_portal_id] || false,
      email_domains: params.key?(:email_domains) ? params[:email_domains] : nil
    }.compact
  end

  def ensure_workspace_strategy!(client)
    return if client.workspace_strategy

    client.build_workspace_strategy
  end

  def apply_primary_contact!(client)
    client.primary_contact = {
      'first_name' => 'Test',
      'last_name' => 'User',
      'email' => 'test@example.com'
    }
  end

  def apply_workspace_strategy!(client)
    client.workspace_strategy.location_attributes = { name: Faker::Name.name }
    client.workspace_strategy.strategy_type = 2
  end

  def stub_client_dependencies(client)
    allow(client)
      .to receive(:create_or_update_workspace_at_fid)
      .and_return(true)
  end

  def workspace_form_setup(account)
    return if account.workspace_form.present?

    workspace_form = account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
    workspace_form.save!
  end

  def create_workspace_user(user, client, account)
    WorkspaceUser.create!(
      user_id: user.id,
      workspace_id: client.display_id,
      account_id: account.id
    )
  end
end
