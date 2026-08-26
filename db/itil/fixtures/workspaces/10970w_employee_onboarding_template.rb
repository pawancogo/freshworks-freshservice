account = Account.current
ob_form = account.employee_onboarding_form

def self.workspace
  Workspace.current
end

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.workspace_name
  Workspace.current.name
end

def self.common_ws_name_id
  "#{workspace_name} #{workspace_id}"
end

def self.common_groups_with_ws_name(onb_tkt_groups,team_name)
  onb_tkt_groups[team_name] || onb_tkt_groups["#{common_ws_name_id} - #{team_name}"]
end

return if ob_form.blank?
c_items = ['ID Card', 'Apple MacBook', 'Zoom']
if account.onboarding_kits.blank? && workspace_id.to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  catalog_items = account.catalog_items.active.visible.where(name: c_items).pluck(:name, :id).to_h
  group_names = ["Service Request Fulfillment Team", "#{common_ws_name_id} - Service Request Fulfillment Team"]
  onb_tkt_groups = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  def self.common_groups_with_ws_name(onb_tkt_groups,team_name)
    onb_tkt_groups[team_name] || onb_tkt_groups["#{common_ws_name_id} - #{team_name}"]
  end

  template_data = [
    {
      name: "Employee Onboarding Request",
      template_data: {
        custom_data: {
          subject: "Employee Onboarding Request",
          group_id: common_groups_with_ws_name(onb_tkt_groups,'Service Request Fulfillment Team'),
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          items: [],
        },
        field_data: {}
      },
      parent_template_id: 1
    },
    {
      name: "Create Email Address",
      template_data: {
        custom_data: {
          subject: "Create Email Address",
          group_id: common_groups_with_ws_name(onb_tkt_groups,'Service Request Fulfillment Team'),
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          items: []
        },
        field_data: {}
      }
    },
    {
      name: "Provide ID Card",
      template_data: {
        custom_data: {
          subject: "Provide ID Card",
          group_id: common_groups_with_ws_name(onb_tkt_groups,'Service Request Fulfillment Team'),
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          items: catalog_items.slice('ID Card').values
        },
        field_data: {}
      }
    },
    {
      name: "Application Access",
      template_data: {
        custom_data: {
            subject: "Application Access",
            group_id: common_groups_with_ws_name(onb_tkt_groups,'Service Request Fulfillment Team'),
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
            items: catalog_items.slice('Zoom').values
        },
        field_data: {}
      }
    },
    {
      name: "Provide Laptop",
      template_data: {
        custom_data: {
            subject: "Provide Laptop",
            group_id: common_groups_with_ws_name(onb_tkt_groups,'Service Request Fulfillment Team'),
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
            items: catalog_items.slice('Apple MacBook').values
        },
        field_data: {}
      }
    }
  ].freeze
  template_data.each do |temp_data|
    begin
      next if account.onboarding_templates.find_by(name: temp_data[:name]).present?
      template = account.onboarding_templates.build(name: temp_data[:name])
      template.template_type = EmployeeOnboardingTemplate::PARENT_TEMPLATES[:onboarding]
      template.template_data = temp_data[:template_data]
      template.parent_template_id = temp_data[:parent_template_id]
      template.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      template.save!
    rescue => e
      Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Error while saving onboarding template, acc: #{Account.current.id}") }
      NewRelic::Agent.notice_error(e, {description: "Error occurred while setting up Emp Onboarding template for ACC ID = #{account.id}"}) if Rails.env.staging?
    end
  end
end
