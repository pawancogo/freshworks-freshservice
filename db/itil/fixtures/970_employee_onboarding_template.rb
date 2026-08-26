account = Account.current
ob_form = account.employee_onboarding_form
return if ob_form.blank?
c_items = ['ID Card', 'Apple MacBook', 'Zoom'].freeze
catalog_items = account.catalog_items.active.visible.where(name: c_items).pluck(:name, :id).to_h

onb_tkt_groups = account.groups.where(name: ['Service Request Fulfillment Team']).pluck(:name, :id).to_h

template_data = [
  {
    name: "Employee Onboarding Request",
    template_data: {
      custom_data: {
        subject: "Employee Onboarding Request",
        group_id: onb_tkt_groups['Service Request Fulfillment Team'],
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
        group_id: onb_tkt_groups['Service Request Fulfillment Team'],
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
        group_id: onb_tkt_groups['Service Request Fulfillment Team'],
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
          group_id: onb_tkt_groups['Service Request Fulfillment Team'],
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
          group_id: onb_tkt_groups['Service Request Fulfillment Team'],
          items: catalog_items.slice('Apple MacBook').values
      },
      field_data: {}
    }
  }
].freeze

template_data.each do |temp_data|
  begin
    template = account.onboarding_templates.build(name: temp_data[:name])
  	template.template_type = EmployeeOnboardingTemplate::PARENT_TEMPLATES[:onboarding]
  	template.template_data = temp_data[:template_data]
  	template.parent_template_id = temp_data[:parent_template_id]
    template.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  	template.save!
  rescue => e
    NewRelic::Agent.notice_error(e, {description: "Error occurred while setting up Emp Onboarding template for ACC ID = #{account.id}"})
  end
end
